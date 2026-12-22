# frozen_string_literal: true

require_relative 'spec_helper'

describe 'varnish_config' do
  step_into :varnish_config
  platform 'ubuntu', '24.04'

  before do
    stub_resources(6.0)
  end

  context 'configure action' do
    recipe do
      varnish_config 'default' do
        major_version 6.0
      end
    end

    it { is_expected.to create_template('/etc/varnish/varnish.params') }
    it { is_expected.to create_cookbook_file('/usr/share/varnish/reload-vcl') }
    it { is_expected.to render_file('/etc/systemd/system/varnish.service').with_content('-T ${VARNISH_ADMIN_LISTEN_ADDRESS}:${VARNISH_ADMIN_LISTEN_PORT}') }
    it { is_expected.not_to render_file('/etc/systemd/system/varnish.service').with_content(/^UMask=/) }
  end

  context 'multiple management listeners' do
    recipe do
      varnish_config 'default' do
        admin_listen_bindings ['127.0.0.1:6082', '[::1]:6083']
      end
    end

    it 'rejects multiple listeners on older installations' do
      stub_resources(7.0)
      expect { chef_run }.to raise_error(Chef::Exceptions::ValidationFailed, /require Varnish 7.1/)
    end

    it 'replaces the single management argument' do
      stub_resources(7.1)
      expect(chef_run).to render_file('/etc/systemd/system/varnish.service').with_content { |unit|
        expect(unit).to include('Environment=VARNISH_ADMIN_RELOAD_BINDING=127.0.0.1:6082')
        expect(unit.scan(/-T (\S+)/).flatten).to eq ['127.0.0.1:6082', '[::1]:6083']
      }
    end
  end

  context 'invalid management port' do
    recipe do
      varnish_config 'default' do
        major_version 6.0
        admin_listen_bindings ['localhost:65536']
      end
    end

    it 'rejects the binding before rendering the unit' do
      expect { chef_run }.to raise_error(Chef::Exceptions::ValidationFailed, /must contain host/)
    end
  end

  context 'with a custom service mask' do
    recipe do
      varnish_config 'default' do
        service_umask '0027'
      end
    end

    it { is_expected.to render_file('/etc/systemd/system/varnish.service').with_content(/^UMask=0027$/) }
  end

  context 'with an invalid service mask' do
    recipe do
      varnish_config 'default' do
        service_umask '0088'
      end
    end

    it 'rejects non-octal digits' do
      expect { chef_run }.to raise_error(Chef::Exceptions::ValidationFailed, /service_umask/)
    end
  end

  context 'with custom daemon parameters' do
    recipe do
      varnish_config 'default' do
        parameters({ 'thread_pool_min' => '100', 'thread_pool_max' => '5000' })
      end
    end

    it 'queues the same delayed restart as a unit change' do
      expect(chef_run.template('/etc/varnish/varnish.params')).to notify('service[varnish]').to(:restart).delayed
      expect(chef_run.template('/etc/systemd/system/varnish.service')).to notify('service[varnish]').to(:restart).delayed
    end

    it 'replaces the defaults with one -p option per parameter' do
      is_expected.to render_file('/etc/varnish/varnish.params')
        .with_content(/^DAEMON_OPTS="-p thread_pool_min=100 -p thread_pool_max=5000 *"$/)
    end
  end

  context 'unconfigure action' do
    recipe do
      varnish_config 'default' do
        major_version 6.0
        action :unconfigure
      end
    end

    it { is_expected.to delete_file('/etc/varnish/varnish.params') }
    it { is_expected.to delete_file('/usr/share/varnish/reload-vcl') }
    it { is_expected.to delete_file('/etc/systemd/system/varnish.service') }
  end

  context 'with a distro Varnish 7 reload command' do
    before do
      allow(::File).to receive(:executable?).and_call_original
      allow(::File).to receive(:executable?).with('/usr/share/varnish/varnishreload').and_return(true)
    end

    recipe do
      varnish_config 'default' do
        major_version 7.1
        service_name 'edge'
        instance_name 'cache'
      end
    end

    it 'uses the packaged reload script for the named unit' do
      is_expected.to render_file('/etc/systemd/system/edge.service').with_content('ExecReload=/usr/share/varnish/varnishreload -n cache')
    end
  end

  context 'with a named service' do
    recipe do
      varnish_config 'default' do
        service_name 'edge.service'
      end
    end

    it 'restarts the named service when either template changes' do
      %w(/etc/systemd/system/edge.service /etc/varnish/varnish.params).each do |path|
        expect(chef_run.template(path)).to notify('service[edge.service]').to(:restart).delayed
      end
    end
  end

  context 'with a path as the service name' do
    recipe do
      varnish_config 'default' do
        service_name 'units/edge'
      end
    end

    it 'requires a unit name' do
      expect { chef_run }.to raise_error(Chef::Exceptions::ValidationFailed, /service_name/)
    end
  end

  context 'with a custom unit location' do
    recipe do
      varnish_config 'default' do
        service_name 'edge'
        conf_path '/opt/units/edge.service'
      end
    end

    it { is_expected.to create_template('/opt/units/edge.service') }
  end

  context 'when removing a stopped service' do
    recipe do
      varnish_config 'default' do
        service_name 'edge'
        notify_service false
        action :unconfigure
      end
    end

    it { is_expected.to delete_file('/etc/systemd/system/edge.service') }

    it 'does not restart a removed unit' do
      expect(chef_run.file('/etc/varnish/varnish.params')).not_to notify('service[edge]')
    end
  end
end
