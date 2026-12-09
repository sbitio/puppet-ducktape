class ducktape::redis::external::monit (
  Boolean $enabled = true,
  Enum['redis', 'valkey'] $provider = 'redis',
  String  $action  = 'restart',
  Hash $conn_tolerance = { cycles => 1 },
  Hash $restart_limit = $ducktape::monit_restart_limit,
) {
  if $enabled {
    if $redis::default_install {
      $connection_test = {
        type     => 'connection',
        port     => $redis::port,
        protocol => 'GENERIC',
        protocol_test => [
          {
            send => "\"SETEX monit_redis-server_${facts['networking']['hostname']} 10 'monit'\\r\\n\"",
            expect => '"OK|-MOVED .*"',
          },
          {
            send => "\"EXISTS monit_redis-server_${facts['networking']['hostname']} 10 'monit'\\r\\n\"",
            expect => '":1|-CROSSSLOT .*"',
          },
        ],
        action => $action,
        tolerance => $conn_tolerance,
      }
      monit::check::service { "${provider}-server":
        group   => $provider,
        pidfile => "/var/run/${provider}/${provider}-server.pid",
        binary  => "/usr/bin/${provider}-server",
        tests   => [$connection_test,],
      }
    }
    else {
      $redis::instances.each |$name, $instance| {
        $_real_bind = $instance['bind'] ? {
          undef => '0.0.0.0',
          default => $instance['bind'],
        }
        $connection_test = {
          type     => 'connection',
          port     => $instance['port'],
          protocol => 'GENERIC',
          protocol_test => [
            {
              send => "\"SETEX monit_redis-server_${facts['networking']['hostname']}_${name} 10 'monit'\\r\\n\"",
              expect => '"OK|-MOVED .*"',
            },
            {
              send => "\"EXISTS monit_redis-server_${facts['networking']['hostname']}_${name} 10 'monit'\\r\\n\"",
              expect => '":1|-CROSSSLOT .*"',
            },
          ],
          action => 'restart',
        }
        monit::check::service { "${provider}-server-${name}":
          group         => $provider,
          # We use matching since pid behaviour is erratic
          matching      => "/usr/bin/${provider}-server ${_real_bind}:${instance['port']}",
          binary        => '/usr/bin/${provider}-server',
          systemd_file  => "/etc/systemd/system/${provider}-server-${name}.service",
          tests         => [$connection_test,],
          restart_limit => $restart_limit,
        }
      }
    }
  }
}
