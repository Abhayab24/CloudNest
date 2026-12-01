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

# Nagios4 monitoring setup for CloudNest
package { 'nagios4':
  ensure => installed,
}

package { 'monitoring-plugins':
  ensure  => installed,
  require => Package['nagios4'],
}

file { '/etc/nagios4/conf.d/cloudnest.cfg':
  ensure  => file,
  source  => '/home/ubuntu/CloudNest/nagios/cloudnest.cfg',
  owner   => 'root',
  group   => 'root',
  mode    => '0644',
  require => Package['nagios4'],
  notify  => Service['nagios4'],
}

file { '/etc/apache2/conf-available/nagios4-cgi.conf':
  ensure  => file,
  source  => '/home/ubuntu/CloudNest/nagios/nagios4-cgi.conf',
  owner   => 'root',
  group   => 'root',
  mode    => '0644',
  require => Package['nagios4'],
  notify  => Service['apache2'],
}

service { 'apache2':
  ensure  => running,
  enable  => true,
  require => [
    Package['nagios4'],
    File['/etc/apache2/conf-available/nagios4-cgi.conf'],
  ],
}

service { 'nagios4':
  ensure  => running,
  enable  => true,
  require => [
    Package['nagios4'],
    Package['monitoring-plugins'],
    File['/etc/nagios4/conf.d/cloudnest.cfg'],
  ],
}
