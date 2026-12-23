find_package(PkgConfig REQUIRED)
pkg_check_modules(DESKTOP REQUIRED IMPORTED_TARGET pangocairo pangoft2 fontconfig gio-2.0 atk atk-bridge-2.0 zlib liblz4)
set(boot "${CHEZ_ROOT}/ta6le/boot/ta6le")
add_library(chez STATIC IMPORTED)
set_target_properties(chez PROPERTIES IMPORTED_LOCATION "${boot}/libkernel.a"
    INTERFACE_INCLUDE_DIRECTORIES "${boot}")
add_executable(main shared/input/selection.c "${adapter}/services.c" "${adapter}/integration.c" "${adapter}/text.c" "${adapter}/access.c")
target_compile_definitions(main PRIVATE MOI_LINUX)
target_include_directories(main PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/../resources")
set_target_properties(main PROPERTIES OUTPUT_NAME moi ENABLE_EXPORTS ON)
target_link_libraries(main PRIVATE chez PkgConfig::DESKTOP m dl pthread rt)
# SDL loads its display, graphics and sound backends by name. They don't
# appear in the linker's dependency graph. Retain their store directories
# in the executable without changing the loader environment for child apps.
if(DEFINED ENV{NIX_CC} OR DEFINED ENV{GUIX_ENVIRONMENT})
    set(store_dirs "")
    foreach(module IN ITEMS x11 xext xcursor xi xfixes xrandr xscrnsaver xtst
            wayland-client wayland-cursor wayland-egl xkbcommon libdecor-0
            libdrm gbm egl gl vulkan alsa libpulse gtk+-3.0)
        pkg_get_variable(dir "${module}" libdir)
        if(dir AND IS_ABSOLUTE "${dir}")
            file(REAL_PATH "${dir}" libdir)
            list(APPEND store_dirs "${libdir}")
        endif()
    endforeach()
    list(REMOVE_DUPLICATES store_dirs)
    set_property(TARGET main APPEND PROPERTY BUILD_RPATH "${store_dirs}")
    set_property(TARGET main APPEND PROPERTY INSTALL_RPATH "${store_dirs}")
endif()
if(MOI_PRODUCTION)
    target_link_options(main PRIVATE -Wl,--strip-debug)
endif()
target_sources(main PRIVATE "${adapter}/file-handlers.c")
