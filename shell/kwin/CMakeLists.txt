# Sélecteur de fenêtres VinX pour KWin (Alt+Tab, ADR 0061) : [TabBox] LayoutName=org.vinx.switcher.
install(DIRECTORY tabbox/org.vinx.switcher DESTINATION "${CMAKE_INSTALL_DATADIR}/kwin/tabbox")
# Dispositions de fenêtres (ADR 0072) : script KWin activé par session/xdg/kwinrc (vinxlayoutsEnabled).
install(DIRECTORY scripts/vinxlayouts DESTINATION "${CMAKE_INSTALL_DATADIR}/kwin/scripts")
