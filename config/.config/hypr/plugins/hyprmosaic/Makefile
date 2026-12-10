# hyprmosaic — mismo esquema que los plugins oficiales (hyprland-plugins/hyprbars).
ifeq ($(CXX),g++)
    EXTRA_FLAGS = --no-gnu-unique
else
    EXTRA_FLAGS =
endif

CXXFLAGS ?= -O2
CXXFLAGS += -shared -fPIC -std=c++2b -Wno-c++11-narrowing
INCLUDES = `pkg-config --cflags pixman-1 libdrm hyprland libinput libudev wayland-server xkbcommon`
LIBS =

SRC = main.cpp MosaicTransformer.cpp Explosion.cpp
TARGET = hyprmosaic.so

all: $(TARGET)

$(TARGET): $(SRC) globals.hpp MosaicTransformer.hpp Explosion.hpp
	$(CXX) $(CXXFLAGS) $(LDFLAGS) $(EXTRA_FLAGS) $(INCLUDES) $(SRC) -o $@ $(LIBS)

clean:
	rm -f ./$(TARGET)

.PHONY: all clean
