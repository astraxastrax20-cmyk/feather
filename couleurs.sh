#!/bin/bash
# À lancer à la racine du dépôt, AVANT la compilation
set -eu

# 1. Violet -> blanc
files=$(grep -rilI --include='*.swift' '848ef9' . || true)
if [ -n "$files" ]; then
  echo "$files" | while IFS= read -r f; do
    perl -pi -e 's/848ef9/FFFFFF/gi' "$f"
    echo "Couleur blanche : $f"
  done
else
  echo "ATTENTION : violet introuvable"
fi

# 2. Texte blanc -> noir, sur les boutons à fond coloré
for name in NBSheetButton SettingsDonationCellView; do
  files=$(grep -rlE --include='*.swift' "struct $name\b" . || true)
  if [ -z "$files" ]; then
    echo "ATTENTION : $name introuvable"
    continue
  fi
  echo "$files" | while IFS= read -r f; do
    perl -pi -e 's/\.white\b/.black/g' "$f"
    echo "Texte noir : $f"
  done
done

# 3. Liens
remplacer() { # $1 = texte à chercher, $2 = expression perl
  files=$(grep -rliIE --include='*.swift' --include='*.plist' --include='*.xcconfig' "$1" . || true)
  if [ -z "$files" ]; then
    echo "ATTENTION : lien introuvable : $1"
    return
  fi
  echo "$files" | while IFS= read -r f; do
    perl -pi -e "$2" "$f"
    echo "Lien modifié : $f"
  done
}
remplacer 'github\.com/sponsors/' 's|https://github\.com/sponsors/[A-Za-z0-9_-]+|https://guns.lol/flooxy|g'
remplacer '/issues/new/choose' 's|/issues/new/choose||g'
remplacer 'github\.com/(claration|khcrysalis)/feather' 's#https://github\.com/(claration|khcrysalis)/feather\b#https://github.com/astraxastrax20-cmyk/feather#gi'

# 4. Dossiers en blanc (écran Fichiers)
perl -pi -e 's/isDir\(url\) \? Color\.yellow/isDir(url) ? Color.white/g' Feather/Views/TabView/TabEnum.swift

# 5. Nom Phenix (la mention « Basé sur Feather (GPL-3.0) » est conservée)
perl -pi -e 's/Text\(Bundle\.main\.exec\)/Text("Phenix")/g' Feather/Views/Settings/About/AboutView.swift
perl -pi -e 's/INFOPLIST_KEY_CFBundleDisplayName = Feather;/INFOPLIST_KEY_CFBundleDisplayName = Phenix;/g' Feather.xcodeproj/project.pbxproj

# 6. Nom affiché du Server Type (le fonctionnement reste « Fully Local »)
perl -pi -e 's/\.localized\("Fully Local"\)/"phenix.com"/g' "Feather/Views/Settings/Installation/Server & SSL/ServerView.swift"

# 7. « Installer après signature » activé par défaut
perl -pi -e 's/post_installAppAfterSigned: false,/post_installAppAfterSigned: true,/' Feather/Backend/Observable/OptionsManager.swift
