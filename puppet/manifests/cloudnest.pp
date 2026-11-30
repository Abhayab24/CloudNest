# CloudNest Puppet Configuration
# CloudNest infrastructure management

package { 'docker.io':
  ensure => installed,
}

package { 'docker-compose-v2':
  ensure  => installed,
  require => Package['docker.io'],
}

service { 'docker':
  ensure  => running,
  enable  => true,
  require => Package['docker.io'],
}

file { '/etc/systemd/system/cloudnest.service':
  ensure  => file,
  content => "[Unit]
Description=CloudNest Application
Requires=docker.service
After=docker.service network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/home/ubuntu/CloudNest
ExecStart=/usr/bin/docker compose up -d
ExecStop=/usr/bin/docker compose down
TimeoutStartSec=0

[Install]
WantedBy=multi-user.target
",
  notify  => Exec['reload-systemd'],
}

exec { 'reload-systemd':
  command     => '/usr/bin/systemctl daemon-reload',
  refreshonly => true,
}

service { 'cloudnest':
  ensure    => running,
  enable    => true,
  require   => File['/etc/systemd/system/cloudnest.service'],
}
