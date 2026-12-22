# frozen_string_literal: true

varnish 'default' do
  major_version 6.0
  if platform?('ubuntu') && node['platform_version'].to_f >= 24.04
    admin_listen_bindings ['127.0.0.1:6082', '127.0.0.1:6083']
  end
  repo_action :nothing
  ncsa_action :configure
  action :install
end
