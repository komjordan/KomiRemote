Name:       komi-remote
Version:    2.0.0
Release:    0
Summary:    Komi Remote
License:    GPL-3.0
URL:        https://komjordan.fr/komi.html
Requires:   gtk3 libxcb1 libXfixes3 alsa-utils libXtst6 libva2 gstreamer-plugins-base gstreamer-plugin-pipewire
Recommends: libayatana-appindicator3-1 xdotool libdrm.so.2()(64bit) libEGL.so.1()(64bit) libGLESv2.so.2()(64bit)
Provides:   libdesktop_drop_plugin.so()(64bit), libdesktop_multi_window_plugin.so()(64bit), libfile_selector_linux_plugin.so()(64bit), libflutter_custom_cursor_plugin.so()(64bit), libflutter_linux_gtk.so()(64bit), libscreen_retriever_plugin.so()(64bit), libtray_manager_plugin.so()(64bit), liburl_launcher_linux_plugin.so()(64bit), libwindow_manager_plugin.so()(64bit), libwindow_size_plugin.so()(64bit), libtexture_rgba_renderer_plugin.so()(64bit)
# libdrmtap is dlopen-ed by the root service only when DRM capture is on, and falls back if it cannot
# load, so its own dependencies (newer glibc, EGL, libdrm) must not become requirements of the package.
# The directory is private to Komi and is not the RustDesk install path.
%global __requires_exclude_from ^/usr/lib/komiremote/.*$
%global __provides_exclude_from ^/usr/lib/komiremote/.*$

# https://docs.fedoraproject.org/en-US/packaging-guidelines/Scriptlets/

%description
Komi Remote, modified RustDesk remote desktop. Coexists with an installed RustDesk.

%prep
# we have no source, so nothing here

%build
# we have no source, so nothing here

# %global __python %{__python3}

%install

mkdir -p "%{buildroot}/usr/share/komiremote" && cp -r ${HBB}/flutter/build/linux/x64/release/bundle/* -t "%{buildroot}/usr/share/komiremote"
mkdir -p "%{buildroot}/usr/bin"
install -Dm 644 $HBB/res/komiremote.service -t "%{buildroot}/usr/share/komiremote/files"
install -Dm 644 $HBB/res/komiremote.desktop -t "%{buildroot}/usr/share/komiremote/files"
install -Dm 644 $HBB/res/komiremote-link.desktop -t "%{buildroot}/usr/share/komiremote/files"
install -Dm 644 $HBB/res/128x128@2x.png "%{buildroot}/usr/share/icons/hicolor/256x256/apps/komiremote.png"
install -Dm 644 $HBB/res/scalable.svg "%{buildroot}/usr/share/icons/hicolor/scalable/apps/komiremote.svg"
mkdir -p "%{buildroot}/usr/lib/komiremote"
so=$(find "${DRMTAP_PREBUILT_DIR:-${HBB}/third_party/libdrmtap/build-pkg}" -maxdepth 1 -type f -name 'libdrmtap.so.0.*' 2>/dev/null || true)
if [ -n "$so" ]; then install -Dm 755 "$so" -t "%{buildroot}/usr/lib/komiremote"; ln -s "$(basename "$so")" "%{buildroot}/usr/lib/komiremote/libdrmtap.so.0"; fi

%files
/usr/share/komiremote/*
/usr/lib/komiremote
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
ln -sf /usr/share/komiremote/komiremote /usr/bin/komiremote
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
    # for uninstall. Do not touch /usr/bin/rustdesk or /usr/share/rustdesk.
    rm /usr/bin/komiremote || true
    rmdir /usr/lib/komiremote || true
    rmdir /usr/share/komiremote || true
    rm /usr/share/applications/komiremote.desktop || true
    rm /usr/share/applications/komiremote-link.desktop || true
    update-desktop-database
  ;;
  1)
    # for upgrade
    rmdir /usr/lib/komiremote || true
  ;;
esac
