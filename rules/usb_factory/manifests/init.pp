class usb_factory {
  include ::packages
  include ::puavo_conf

  # Bump the version together with the checksums from the release.
  $version     = '0.1.0'
  $release_url = "https://github.com/puavo-org/usb-factory/releases/download/${version}"
  $checksums   = {
    'amd64' => [ 'x64',
                 '8dfbc3891853037de4fd6124bdb406c82fc8884b95b194e72d53e079b991ea50' ],
    'arm64' => [ 'arm64',
                 '21459d50108eec52b2fcd099710b1276e7d7f071bf67d2ebf7a81c299709ed19' ],
  }

  $architecture = $facts['os']['architecture']
  unless $architecture in $checksums {
    fail("usb-factory is not released for ${architecture}")
  }
  [ $release_arch, $checksum ] = $checksums[$architecture]

  $appimage    = "usb-factory-linux-${release_arch}.AppImage"
  $install_dir = "/opt/usb-factory/${version}"
  $executable  = "${install_dir}/squashfs-root/usr/bin/usb-factory"

  file {
    # Remove the previous versions.
    '/opt/usb-factory':
      ensure       => directory,
      force        => true,
      purge        => true,
      recurse      => true,
      recurselimit => 1;

    $install_dir:
      ensure => directory;

    "${install_dir}/${appimage}":
      ensure         => file,
      checksum       => 'sha256',
      checksum_value => $checksum,
      mode           => '0755',
      source         => "${release_url}/${appimage}";

    '/etc/systemd/system/usb-factory.service':
      require => [ File['/usr/local/sbin/usb-factory']
                 , Group['usb-factory']
                 , Package['systemd'] ],
      source  => 'puppet:///modules/usb_factory/usb-factory.service';

    '/etc/systemd/system/usb-factory.socket':
      require => [ File['/etc/systemd/system/usb-factory.service']
                 , Group['usb-factory']
                 , Package['systemd'] ],
      source  => 'puppet:///modules/usb_factory/usb-factory.socket';

    '/usr/local/sbin/usb-factory':
      ensure  => link,
      require => Exec['extract usb-factory'],
      target  => $executable;
  }

  # Extract the AppImage so that the daemon does not need FUSE.
  exec {
    'extract usb-factory':
      command => "/bin/sh -c 'rm -rf squashfs-root && ./${appimage} --appimage-extract >/dev/null'",
      creates => $executable,
      cwd     => $install_dir,
      require => File["${install_dir}/${appimage}"];
  }

  # The members may use the daemon to write any disk.
  group {
    'usb-factory':
      ensure => present,
      system => true;
  }

  ::puavo_conf::definition {
    'puavo-usb-factory.json':
      source => 'puppet:///modules/usb_factory/puavo-usb-factory.json';
  }

  Package <| title == systemd |>
}
