cmake_minimum_required(VERSION 3.22)
project(santaura-blur LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_VISIBILITY_PRESET hidden)
set(CMAKE_AUTOMOC ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets DBus)

# Every Qt program loads the first one, so it only checks the program's name. The second does the work.
add_library(santaurablur MODULE gate.cpp)
target_link_libraries(santaurablur PRIVATE Qt6::Core Qt6::Gui)
add_library(window MODULE blur.cpp menus.cpp follower.cpp follower.h)
target_include_directories(window PRIVATE ${SANTAURA_TOKENS_DIR})
target_link_libraries(window PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets Qt6::DBus)
foreach(part santaurablur window)
    set_target_properties(${part} PROPERTIES PREFIX "")
    target_compile_options(${part} PRIVATE -Wall -Wextra -Wpedantic -Wshadow -Werror)
endforeach()
