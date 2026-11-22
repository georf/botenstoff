# frozen_string_literal: true

# Supervisor, dispatcher, worker and scheduler run as threads of one process instead of four processes
# (bin/jobs and rake solid_queue:start read the mode when the supervisor starts). Worker threads: config/queue.yml.
ENV['SOLID_QUEUE_SUPERVISOR_MODE'] ||= 'async'
