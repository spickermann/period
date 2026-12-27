# frozen_string_literal: true

module Period
  class Railtie < Rails::Railtie
    initializer "period.active_record" do
      ActiveSupport.on_load(:active_record) do
        require "period/active_record"
      end
    end
  end
end
