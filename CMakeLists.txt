cmake_minimum_required(VERSION 3.21)

project(Penguin
    VERSION 0.1.0
    DESCRIPTION "A modern, modular file manager for Linux/BSD"
    LANGUAGES CXX
)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
set(CMAKE_AUTOUIC ON)

set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS
    Core
    Gui
    Qml
    Quick
    QuickControls2
    Svg
    Concurrent
)

qt_standard_project_setup()

qt_add_executable(penguin
    src/app/main.cpp
)

target_sources(penguin PRIVATE
    src/core/AppCore.cpp
    src/core/AppCore.h
    src/core/ThemeManager.cpp
    src/core/ThemeManager.h
    src/core/IconTheme.cpp
    src/core/IconTheme.h
    src/core/FileSystemModel.cpp
    src/core/FileSystemModel.h
    src/core/FileOperations.cpp
    src/core/FileOperations.h
)

qt_add_resources(penguin "penguin-qml"
    PREFIX "/qml"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}/assets/qml"
    FILES
    assets/qml/Main.qml
    assets/qml/components/BrowserPage.qml
    assets/qml/components/FileView.qml
    assets/qml/components/StatusBar.qml
    assets/qml/components/Icon.qml
    assets/qml/components/SearchBar.qml
    assets/qml/components/Toolbar.qml
    assets/qml/components/SideBar.qml
    assets/qml/components/PropertiesDialog.qml
    assets/qml/components/TIconButton.qml
    assets/qml/components/ModernMenu.qml
    assets/qml/components/ModernMenuItem.qml
    assets/qml/components/ModernMenuSeparator.qml
    assets/qml/components/ModernScrollBar.qml
)

qt_add_resources(penguin "penguin-icons"
    PREFIX "/icons"
    BASE "${CMAKE_CURRENT_SOURCE_DIR}/assets/icons"
    FILES
    assets/icons/default/folder.svg
    assets/icons/default/file.svg
    assets/icons/default/image.svg
    assets/icons/default/video.svg
    assets/icons/default/audio.svg
    assets/icons/default/document.svg
    assets/icons/default/archive.svg
    assets/icons/default/code.svg
    assets/icons/default/drive.svg
    assets/icons/default/home.svg
    assets/icons/default/search.svg
    assets/icons/default/up.svg
    assets/icons/default/back.svg
    assets/icons/default/forward.svg
    assets/icons/default/reload.svg
    assets/icons/default/trash.svg
    assets/icons/default/close.svg
    assets/icons/default/grid.svg
    assets/icons/default/list.svg
    assets/icons/default/preview.svg
    assets/icons/default/settings.svg
    assets/icons/default/add.svg
    assets/icons/default/sun.svg
    assets/icons/default/moon.svg
    assets/icons/default/cut.svg
    assets/icons/default/copy.svg
    assets/icons/default/paste.svg
    assets/icons/default/rename.svg
    assets/icons/default/newfolder.svg
    assets/icons/default/info.svg
    assets/icons/default/desktop.svg
    assets/icons/default/downloads.svg
    assets/icons/default/menu.svg
    assets/icons/default/sidepanel.svg
    assets/icons/default/check.svg
    assets/icons/default/minus.svg
    assets/icons/default/link.svg
    assets/icons/default/open.svg
)

target_link_libraries(penguin PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Svg
    Qt6::Concurrent
)

target_include_directories(penguin PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}/src/core"
)

set_target_properties(penguin PROPERTIES
    WIN32_EXECUTABLE TRUE
    MACOSX_BUNDLE FALSE
)

enable_testing()
add_test(NAME smoke COMMAND penguin --smoke-test)
set_tests_properties(smoke PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")

# History/nav regression check (back/forward arrows + currentPage refresh).
# Only exists in debug builds (guarded by QT_DEBUG in main.cpp).
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    add_test(NAME nav COMMAND penguin --nav-test)
    set_tests_properties(nav PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
endif()
