# VinX Studio (ADR 0084) : dessiner une page de Paramètres ou un widget, en QML.
qt_add_executable(vinx-studio main.cpp)
qt_add_qml_module(vinx-studio
    URI Vinx.Studio
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    NO_PLUGIN
    SOURCES
        studiofile.h studiofile.cpp
    QML_FILES
        Main.qml Render.qml Check.qml
        Project.qml Document.js Components.js
        ComponentList.qml Structure.qml Stage.qml Inspector.qml CodeView.qml ClaudePanel.qml
        Field.qml Chips.qml Strip.qml
        StudioWidget.qml StudioCode.qml StudioEmpty.qml
)
target_include_directories(vinx-studio PRIVATE "${PROJECT_SOURCE_DIR}/apps" "${CMAKE_CURRENT_SOURCE_DIR}")
target_link_libraries(vinx-studio PRIVATE Qt6::Gui Qt6::Quick Qt6::DBus)
vinx_window_shadow(vinx-studio)
target_compile_definitions(vinx-studio PRIVATE VINX_BUILD_QML_DIR="${QT_QML_OUTPUT_DIRECTORY}" VINX_VERSION="${PROJECT_VERSION}")
install(TARGETS vinx-studio RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")
install(FILES org.vinx.studio.desktop DESTINATION "${CMAKE_INSTALL_DATADIR}/applications")
