# Terminal VinX (ADR 0025) : Qt Widgets + QTermWidget (moteur de terminal de LXQt, sans KDE).
# Construit seulement si QTermWidget pour Qt 6 est présent (Debian : libqtermwidget-dev).
find_package(qtermwidget6 QUIET)
if(qtermwidget6_FOUND)
    qt_add_executable(vinx-terminal main.cpp terminalwindow.cpp terminalwindow.h termtheme.h)
    target_link_libraries(vinx-terminal PRIVATE Qt6::Widgets qtermwidget6 vinx::tokens)
    # Invite et couleurs VinX pour bash (ADR 0078).
    target_compile_definitions(vinx-terminal PRIVATE VINX_TERMINAL_BASHRC="${CMAKE_INSTALL_FULL_DATADIR}/vinx/terminal/bashrc")
    install(FILES bashrc DESTINATION "${CMAKE_INSTALL_DATADIR}/vinx/terminal")
    install(TARGETS vinx-terminal RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")
    install(FILES org.vinx.terminal.desktop DESTINATION "${CMAKE_INSTALL_DATADIR}/applications")
    # Seulement quand le Terminal VinX existe : Konsole masqué, terminal par défaut de la session.
    install(FILES org.kde.konsole.desktop DESTINATION "${CMAKE_INSTALL_DATADIR}/vinx/data/applications")
    install(FILES kdeglobals DESTINATION "${CMAKE_INSTALL_DATADIR}/vinx/xdg")
    message(STATUS "Terminal VinX : activé")
else()
    message(STATUS "Terminal VinX : QTermWidget (Qt 6) introuvable — non construit")
endif()
