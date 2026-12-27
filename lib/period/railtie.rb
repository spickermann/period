# frozen_string_literal: true

module Period
  autoload :ActiveRecordIntegration, "period/active_record/integration"

  class Railtie < Rails::Railtie
    initializer "period.active_record" do
      ActiveSupport.on_load(:active_record) do
        Period::ActiveRecordIntegration.install
      end
    end
  end
end
