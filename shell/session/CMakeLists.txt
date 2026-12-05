# Session « VinX OS » proposée par l'écran de connexion (SDDM).
install(PROGRAMS vinx-session DESTINATION "${CMAKE_INSTALL_BINDIR}")
install(PROGRAMS vinx-shell-autostart DESTINATION "${CMAKE_INSTALL_LIBEXECDIR}")
install(PROGRAMS vinx-session-setup vinx-safe-notice DESTINATION "lib/vinx")
install(FILES vinx.desktop DESTINATION "${CMAKE_INSTALL_DATADIR}/wayland-sessions")
install(FILES org.vinx.shell.desktop DESTINATION "${CMAKE_INSTALL_SYSCONFDIR}/xdg/autostart")
install(FILES plasmashell-vinx.conf DESTINATION "lib/systemd/user/plasma-plasmashell.service.d")
install(FILES xdg/kwinrc xdg/mimeapps.list xdg/kde-mimeapps.list DESTINATION "${CMAKE_INSTALL_DATADIR}/vinx/xdg")
# Applications KDE remplacées par VinX, masquées dans la session VinX seulement (ADR 0025).
install(DIRECTORY data/applications DESTINATION "${CMAKE_INSTALL_DATADIR}/vinx/data")
install(PROGRAMS vinx-shellctl DESTINATION "${CMAKE_INSTALL_BINDIR}")
install(FILES org.vinx.shellctl.search.desktop org.vinx.shellctl.control.desktop org.vinx.shellctl.calendar.desktop org.vinx.shellctl.clipboard.desktop org.vinx.shellctl.emoji.desktop org.vinx.shellctl.shortcuts.desktop org.vinx.shellctl.game.desktop
        org.vinx.shellctl.volume-up.desktop org.vinx.shellctl.volume-down.desktop org.vinx.shellctl.volume-mute.desktop org.vinx.shellctl.brightness-up.desktop org.vinx.shellctl.brightness-down.desktop
        org.vinx.shellctl.media-play.desktop org.vinx.shellctl.media-next.desktop org.vinx.shellctl.media-previous.desktop
        DESTINATION "${CMAKE_INSTALL_DATADIR}/applications")
# Lu par Firefox ESR au démarrage (préférences par défaut du dossier de l'application).
install(FILES firefox/vinx-titlebar.js DESTINATION "lib/firefox-esr/defaults/pref")
# Session VinX autonome, sans Plasma (ADR 0053) : proposée à côté de « VinX OS » pendant l'essai.
install(FILES standalone/vinx-standalone.desktop DESTINATION "${CMAKE_INSTALL_DATADIR}/wayland-sessions")
install(PROGRAMS standalone/vinx-session-standalone standalone/vinx-session-inner DESTINATION "lib/vinx")
install(FILES standalone/vinx-session.target standalone/vinx-shell.service standalone/vinx-shell-fallback.service DESTINATION "lib/systemd/user")
