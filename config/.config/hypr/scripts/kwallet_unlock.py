#!/usr/bin/env python3
"""Auto-unlock de KWallet bajo GDM + Hyprland.

GDM mata el kwalletd6 que pam_kwallet5 lanza con las credenciales del login
(vive en el cgroup del greeter, destruido segundos después de iniciar sesión),
así que el flujo PAM estándar no sirve. En su lugar:

  --setup : pide la contraseña del wallet una vez, deriva el hash PAM
            (PBKDF2-SHA512, idéntico al de kwallet-pam), verifica que abre el
            wallet y lo guarda en gnome-keyring (que sí se auto-desbloquea
            fiablemente vía gkr-pam).
  (sin args, al inicio de sesión): lee el hash desde gnome-keyring y abre el
            wallet vía org.kde.KWallet.pamOpen sobre el kwalletd6 activado por
            DBus, que vive en app.slice y sobrevive al greeter.

Se guarda el hash (56 bytes, ligado al salt del wallet), nunca la contraseña.
Si cambias la contraseña del wallet, vuelve a ejecutar --setup.
"""

import base64
import getpass
import sys
import time
from pathlib import Path

import gi

gi.require_version("Secret", "1")
from gi.repository import Gio, GLib, Secret

# Deben coincidir con kwallet-pam (pam_kwallet.c): KWALLET_PAM_KEYSIZE,
# KWALLET_PAM_SALTSIZE, KWALLET_PAM_ITERATIONS. Si divergen, el hash no abre.
PAM_KEY_SIZE = 56
PAM_SALT_SIZE = 56
PAM_ITERATIONS = 50_000

WALLET_NAME = "kdewallet"
SALT_FILE = Path.home() / ".local/share/kwalletd" / f"{WALLET_NAME}.salt"

KWALLETD_BUS_NAME = "org.kde.kwalletd6"
KWALLETD_OBJECT_PATH = "/modules/kwalletd6"
KWALLETD_INTERFACE = "org.kde.KWallet"

HASH_SCHEMA = Secret.Schema.new(
    "org.kde.kwallet.pam-hash",
    Secret.SchemaFlags.NONE,
    {"wallet": Secret.SchemaAttributeType.STRING},
)

SECRET_SERVICE_TIMEOUT_S = 15  # gnome-keyring puede seguir arrancando
WALLET_OPEN_TIMEOUT_S = 5  # pamOpen es NoReply; isOpen confirma


def compute_pam_hash(password: str) -> bytes:
    import hashlib

    salt = SALT_FILE.read_bytes()[:PAM_SALT_SIZE]
    if len(salt) < PAM_SALT_SIZE:
        raise ValueError(f"salt corrupto en {SALT_FILE}: {len(salt)} bytes")
    return hashlib.pbkdf2_hmac(
        "sha512", password.encode(), salt, PAM_ITERATIONS, dklen=PAM_KEY_SIZE
    )


def kwalletd_proxy() -> Gio.DBusProxy:
    return Gio.DBusProxy.new_for_bus_sync(
        Gio.BusType.SESSION,
        Gio.DBusProxyFlags.NONE,
        None,
        KWALLETD_BUS_NAME,
        KWALLETD_OBJECT_PATH,
        KWALLETD_INTERFACE,
        None,
    )


def wallet_is_open(proxy: Gio.DBusProxy) -> bool:
    reply = proxy.call_sync(
        "isOpen",
        GLib.Variant("(s)", (WALLET_NAME,)),
        Gio.DBusCallFlags.NONE,
        -1,
        None,
    )
    return reply.unpack()[0]


def unlock_wallet(pam_hash: bytes) -> bool:
    proxy = kwalletd_proxy()
    if wallet_is_open(proxy):
        return True
    proxy.call_sync(
        "pamOpen",
        GLib.Variant("(sayi)", (WALLET_NAME, pam_hash, 0)),
        Gio.DBusCallFlags.NONE,
        -1,
        None,
    )
    deadline = time.monotonic() + WALLET_OPEN_TIMEOUT_S
    while time.monotonic() < deadline:
        if wallet_is_open(proxy):
            return True
        time.sleep(0.2)
    return False


def store_hash(pam_hash: bytes) -> None:
    Secret.password_store_sync(
        HASH_SCHEMA,
        {"wallet": WALLET_NAME},
        Secret.COLLECTION_DEFAULT,
        f"KWallet PAM hash ({WALLET_NAME})",
        base64.b64encode(pam_hash).decode(),
        None,
    )


def load_hash() -> bytes | None:
    deadline = time.monotonic() + SECRET_SERVICE_TIMEOUT_S
    while True:
        try:
            encoded = Secret.password_lookup_sync(
                HASH_SCHEMA, {"wallet": WALLET_NAME}, None
            )
            return base64.b64decode(encoded) if encoded else None
        except GLib.Error:
            if time.monotonic() >= deadline:
                raise
            time.sleep(1)


def run_setup() -> int:
    password = getpass.getpass(f"Contraseña del wallet '{WALLET_NAME}': ")
    pam_hash = compute_pam_hash(password)
    if not unlock_wallet(pam_hash):
        print(
            "El hash no abrió el wallet: la contraseña no coincide "
            "(o el wallet usa cifrado GPG, que pamOpen no soporta).",
            file=sys.stderr,
        )
        return 1
    store_hash(pam_hash)
    print("Hash verificado (wallet abierto) y guardado en gnome-keyring.")
    return 0


def run_session_unlock() -> int:
    pam_hash = load_hash()
    if pam_hash is None:
        print(
            f"No hay hash guardado para '{WALLET_NAME}'. "
            f"Ejecuta: {sys.argv[0]} --setup",
            file=sys.stderr,
        )
        return 1
    if not unlock_wallet(pam_hash):
        print(
            "pamOpen no abrió el wallet. ¿Cambió la contraseña? "
            f"Re-ejecuta: {sys.argv[0]} --setup",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(run_setup() if "--setup" in sys.argv[1:] else run_session_unlock())
