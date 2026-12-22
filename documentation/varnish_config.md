# varnish_config

[Back to resource list](../README.md#resources)

Configures the Varnish service through the systemd unit and `/etc/varnish/varnish.params`.

## Actions

| Action | Description |
| --- | --- |
| `:configure` | Creates the varnish configuration file from template |
| `:unconfigure` | Removes the files created by `:configure` |

## Properties

| Name | Type | Default |
| --- | --- | --- |
| `service_name` | String | `'varnish'` |
| `conf_path` | String | `/etc/systemd/system/<service_name>.service` |
| `notify_service` | Boolean | `true` |
| `conf_source`              | String                  | `default_systemd.erb`               |
| `max_open_files`           | Integer                 | `131_072`                           |
| `max_locked_memory`        | Integer                 | `82_000`                            |
| `service_umask`            | String                  | systemd default                     |
| `parameters`               | Hash                    | thread pool defaults below          |
| `major_version`            | Minor supported release | installed major version             |
| `instance_name`            | String                  | Node hostname                       |
| `listen_address`           | String                  | `nil`                               |
| `listen_port`              | Integer                 | `6081`                              |
| `secondary_listen_address` | String                  | `nil`                               |
| `secondary_listen_port`    | Integer                 | `nil`                               |
| `admin_listen_address`     | String                  | `'127.0.0.1'`                       |
| `admin_listen_bindings` | Array | `[]` |
| `admin_listen_port`        | Integer                 | `6082`                              |
| `storage`                  | `'malloc'` or `'file'`  | `'file'`                            |
| `file_storage_path`        | String                  | `'/var/lib/varnish/%s_storage.bin'` |
| `file_storage_size`        | String                  | `'1G'`                              |
| `malloc_percent`           | Integer                 | `33`                                |
| `malloc_size`              | String                  | `nil`                               |
| `path_to_secret`           | String                  | `'/etc/varnish/secret'`             |
| `reload_cmd`               | String                  | version/platform default            |

Use `service_name` with or without the `.service` suffix. An explicit
`conf_path` overrides the unit location. Set `notify_service false` to
suppress restarts when managing a stopped service.

Set `service_umask` to three octal digits with an optional leading zero to
set `UMask=` in the systemd unit. Omit it to inherit the systemd default.
Chef's `umask` property applies only while Chef converges the resource.

Each entry in `parameters` adds a `-p key=value` option to the daemon.
Passing a hash replaces the following defaults.

```ruby
{
  'thread_pools' => '4',
  'thread_pool_min' => '5',
  'thread_pool_max' => '500',
  'thread_pool_timeout' => '300'
}
```

## Examples

A non-empty list replaces the single admin address and port in the systemd unit.
Multiple listeners require Varnish 7.1 or later.
The bundled reload script uses the first listener.
Use trusted interfaces only. Keep IPv6 addresses in brackets.

```ruby
varnish_config 'default' do
  admin_listen_bindings ['127.0.0.1:6082', '[::1]:6083']
end
```

```ruby
varnish_config 'default' do
  listen_address '0.0.0.0'
  listen_port 80
  storage 'malloc'
  malloc_percent 33
end
```

Call `parameters({...})` without a space before the opening parenthesis.
Using `parameters = {...}` assigns a local Ruby variable and leaves the
resource defaults in effect. Changes to `/etc/varnish/varnish.params`
schedule a Varnish restart at the end of the Chef run.

```ruby
varnish_config 'default' do
  service_umask '0027'
  parameters({ 'thread_pool_min' => '100', 'thread_pool_max' => '5000' })
end
```
