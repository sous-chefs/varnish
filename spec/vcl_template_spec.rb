# frozen_string_literal: true

require_relative 'spec_helper'

describe 'vcl_template' do
  step_into :vcl_template
  platform 'ubuntu', '24.04'

  before do
    stub_resources(6.0)
  end

  context 'configure action' do
    recipe do
      vcl_template 'default.vcl' do
        service_name 'edge'
      end
    end

    it 'reloads the configured service' do
      expect(chef_run.template('/etc/varnish/default.vcl')).to notify('service[edge]').to(:reload).delayed
    end

    it { is_expected.to create_template('/etc/varnish/default.vcl') }
  end

  context 'unconfigure action' do
    recipe do
      vcl_template 'default.vcl' do
        service_name 'edge'
        action :unconfigure
      end
    end

    it 'reloads the configured service after deletion' do
      expect(chef_run.file('/etc/varnish/default.vcl')).to notify('service[edge]').to(:reload).delayed
    end

    it { is_expected.to delete_file('/etc/varnish/default.vcl') }
  end

  context 'when removing a stopped service' do
    recipe do
      vcl_template 'default.vcl' do
        service_name 'edge'
        notify_service false
        action :unconfigure
      end
    end

    it 'does not reload a stopped service' do
      expect(chef_run.file('/etc/varnish/default.vcl')).not_to notify('service[edge]')
    end
  end
end
