Name:       komi-remote
Version:    2.0.0
Release:    0
Summary:    Komi Remote
License:    GPL-3.0
URL:        https://komjordan.fr/komi.html
Requires:   gtk3 libxcb libXfixes alsa-lib libva2 gstreamer1-plugins-base
Recommends: libayatana-appindicator-gtk3 libxdo

# https://docs.fedoraproject.org/en-US/packaging-guidelines/Scriptlets/

%description
Komi Remote, modified RustDesk remote desktop. Coexists with an installed RustDesk.
Sciter build: the binary is installed as komiremote so it does not replace an installed RustDesk.

%prep
# we have no source, so nothing here

%build
# we have no source, so nothing here

%global __python %{__python3}

%install
mkdir -p %{buildroot}/usr/bin/
mkdir -p %{buildroot}/usr/share/komiremote/
mkdir -p %{buildroot}/usr/share/komiremote/files/
mkdir -p %{buildroot}/usr/share/icons/hicolor/256x256/apps/
mkdir -p %{buildroot}/usr/share/icons/hicolor/scalable/apps/
install -m 755 $HBB/target/release/rustdesk %{buildroot}/usr/bin/komiremote
install $HBB/libsciter-gtk.so %{buildroot}/usr/share/komiremote/libsciter-gtk.so
install $HBB/res/komiremote.service %{buildroot}/usr/share/komiremote/files/
install $HBB/res/128x128@2x.png %{buildroot}/usr/share/icons/hicolor/256x256/apps/komiremote.png
install $HBB/res/scalable.svg %{buildroot}/usr/share/icons/hicolor/scalable/apps/komiremote.svg
install $HBB/res/komiremote.desktop %{buildroot}/usr/share/komiremote/files/
install $HBB/res/komiremote-link.desktop %{buildroot}/usr/share/komiremote/files/

%files
/usr/bin/komiremote
/usr/share/komiremote/libsciter-gtk.so
/usr/share/komiremote/files/komiremote.service
/usr/share/icons/hicolor/256x256/apps/komiremote.png
/usr/share/icons/hicolor/scalable/apps/komiremote.svg
/usr/share/komiremote/files/komiremote.desktop
/usr/share/komiremote/files/komiremote-link.desktop

%changelog
# let's skip this for now

%pre
# can do something for centos7
case "$1" in
  1)
    # for install
  ;;
  2)
    # for upgrade
    systemctl stop komiremote || true
  ;;
esac

%post
cp /usr/share/komiremote/files/komiremote.service /etc/systemd/system/komiremote.service
cp /usr/share/komiremote/files/komiremote.desktop /usr/share/applications/
cp /usr/share/komiremote/files/komiremote-link.desktop /usr/share/applications/
systemctl daemon-reload
systemctl enable komiremote
systemctl start komiremote
update-desktop-database

%preun
case "$1" in
  0)
    # for uninstall
    systemctl stop komiremote || true
    systemctl disable komiremote || true
    rm /etc/systemd/system/komiremote.service || true
  ;;
  1)
    # for upgrade
  ;;
esac

%postun
case "$1" in
  0)
    # for uninstall. Do not remove RustDesk's desktop files.
    rm /usr/share/applications/komiremote.desktop || true
    rm /usr/share/applications/komiremote-link.desktop || true
    update-desktop-database
  ;;
  1)
    # for upgrade
  ;;
esac
