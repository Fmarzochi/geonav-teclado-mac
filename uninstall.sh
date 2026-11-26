#!/bin/sh
launchctl bootout "gui/$(id -u)/local.geonav.teclado" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/local.geonav.teclado.plist"
rm -rf "$HOME/Library/Application Support/GeonavTeclado"
echo "Removed. You can also remove geonav-teclado from System Settings > Privacy & Security > Accessibility."
echo "Removido. Se quiser, tire geonav-teclado da lista de Acessibilidade nos Ajustes do Sistema."
