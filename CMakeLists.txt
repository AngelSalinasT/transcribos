cmake_minimum_required(VERSION 3.16)
project(estranscribe VERSION 1.0.0 LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Detectar arquitectura Apple Silicon para habilitar Metal automáticamente
if(APPLE AND CMAKE_SYSTEM_PROCESSOR STREQUAL "arm64")
    set(GGML_METAL ON CACHE BOOL "Enable Metal acceleration on Apple Silicon")
    message(STATUS "Apple Silicon detected - enabling Metal acceleration")
else()
    set(GGML_METAL OFF CACHE BOOL "Metal not available on this platform")
endif()

# Opciones de compilación
option(BUILD_SHARED_LIBS "Build shared libraries" OFF)

# Configuración para whisper.cpp
set(WHISPER_BUILD_TESTS OFF CACHE BOOL "Disable whisper.cpp tests")
set(WHISPER_BUILD_EXAMPLES OFF CACHE BOOL "Disable whisper.cpp examples")

# Añadir whisper.cpp como subdirectorio
if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/third_party/whisper.cpp/CMakeLists.txt")
    add_subdirectory(third_party/whisper.cpp)
else()
    message(FATAL_ERROR "whisper.cpp not found. Run: git submodule update --init --recursive")
endif()

# Headers del proyecto
include_directories(src)

# Archivos fuente
set(SOURCES
    src/main.cpp
    src/audio.cpp
)

# Crear ejecutable principal
add_executable(estranscribe ${SOURCES})

# Enlaces con whisper y dependencias del sistema
target_link_libraries(estranscribe 
    whisper
    ${CMAKE_THREAD_LIBS_INIT}
)

# Flags específicos para macOS
if(APPLE)
    # Buscar y enlazar frameworks necesarios
    find_library(FOUNDATION_FRAMEWORK Foundation)
    find_library(METAL_FRAMEWORK Metal)
    find_library(METALKIT_FRAMEWORK MetalKit)
    find_library(ACCELERATE_FRAMEWORK Accelerate)
    
    target_link_libraries(estranscribe
        ${FOUNDATION_FRAMEWORK}
        ${ACCELERATE_FRAMEWORK}
    )
    
    # Enlazar Metal si está disponible
    if(GGML_METAL AND METAL_FRAMEWORK AND METALKIT_FRAMEWORK)
        target_link_libraries(estranscribe
            ${METAL_FRAMEWORK}
            ${METALKIT_FRAMEWORK}
        )
        message(STATUS "Metal frameworks linked successfully")
    endif()
    
    # Configurar deployment target mínimo
    set_target_properties(estranscribe PROPERTIES
        MACOSX_DEPLOYMENT_TARGET "11.0"
    )
endif()

# Configuración para Release por defecto
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release)
endif()

# Flags de optimización
if(CMAKE_BUILD_TYPE STREQUAL "Release")
    target_compile_options(estranscribe PRIVATE 
        -O3 
        -DNDEBUG
        -march=native
    )
endif()

# Flags de debug
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    target_compile_options(estranscribe PRIVATE 
        -g 
        -Wall 
        -Wextra
    )
endif()

# Instalar ejecutable
install(TARGETS estranscribe 
        RUNTIME DESTINATION bin)

# Mensaje informativo
message(STATUS "")
message(STATUS "==========================================")
message(STATUS "  estranscribe - Transcripción con Whisper.cpp")
message(STATUS "==========================================")
message(STATUS "Build type: ${CMAKE_BUILD_TYPE}")
message(STATUS "C++ standard: ${CMAKE_CXX_STANDARD}")
message(STATUS "Platform: ${CMAKE_SYSTEM_NAME} ${CMAKE_SYSTEM_PROCESSOR}")
message(STATUS "Metal support: ${GGML_METAL}")
message(STATUS "")
message(STATUS "Compilar con: cmake --build . --config ${CMAKE_BUILD_TYPE}")
message(STATUS "==========================================")