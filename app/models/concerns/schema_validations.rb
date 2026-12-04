# frozen_string_literal: true

# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.

# generated from version 20261204120000

module SchemaValidations
  extend ActiveSupport::Concern

  mattr_accessor :relaxed, default: false

  def self.relaxed!
    self.relaxed = true
  end

  def self.relaxed?
    relaxed
  end

  included do
    class_attribute :schema_validations_excluded_columns, default: %i[id created_at updated_at type]
    class_attribute :schema_validations_called, default: false

    if defined?(Rails::Railtie) && (Rails.env.development? || Rails.env.test?)
      TracePoint.trace(:end) do |t|
        if t.self.respond_to?(:schema_validations_called) &&
           t.self < ApplicationRecord &&
           !t.self.abstract_class? &&
           !t.self.schema_validations_called &&
           !SchemaValidations.relaxed?
          raise "#{t.self}: schema_validations or skip_schema_validations missing"
        end
      end
    end
  end

  class_methods do
    def schema_validations(exclude: [], schema_table_name: table_name)
      self.schema_validations_called = true
      self.schema_validations_excluded_columns += exclude.map(&:to_sym)

      if SchemaValidations.relaxed?
        try("dbv_#{schema_table_name}_validations", enums: defined_enums.keys.map(&:to_sym))
      else
        send("dbv_#{schema_table_name}_validations", enums: defined_enums.keys.map(&:to_sym))
      end
    end

    def skip_schema_validations
      self.schema_validations_called = true
    end

    def dbv_active_storage_attachments_validations(enums: [])
      belongs_to_presence_validations_for([:blob_id, :record_id])
      belongs_to_uniqueness_validations_for([["record_type", "record_id", "name", "blob_id"]])
      uniqueness_validations_for([["record_type", "record_id", "name", "blob_id"]])
      validates_with_filter :blob_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:blob_id)
      validates_with_filter :blob_id, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :name, {presence: {}}
      validates_with_filter :record_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:record_id)
      validates_with_filter :record_id, {presence: {}}
      validates_with_filter :record_type, {presence: {}}
    end

    def dbv_active_storage_blobs_validations(enums: [])
      belongs_to_presence_validations_for([:byte_size])
      belongs_to_uniqueness_validations_for([["key"]])
      uniqueness_validations_for([["key"]])
      validates_with_filter :byte_size, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:byte_size)
      validates_with_filter :byte_size, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :filename, {presence: {}}
      validates_with_filter :key, {presence: {}}
      validates_with_filter :service_name, {presence: {}}
    end

    def dbv_active_storage_variant_records_validations(enums: [])
      belongs_to_presence_validations_for([:blob_id])
      belongs_to_uniqueness_validations_for([["blob_id", "variation_digest"]])
      uniqueness_validations_for([["blob_id", "variation_digest"]])
      validates_with_filter :blob_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:blob_id)
      validates_with_filter :blob_id, {presence: {}}
      validates_with_filter :variation_digest, {presence: {}}
    end

    def dbv_article_files_validations(enums: [])
      belongs_to_presence_validations_for([:article_id, :user_id])
      validates_with_filter :article_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:article_id)
      validates_with_filter :article_id, {presence: {}}
      validates_with_filter :conversion_error, {length: {allow_nil: true, maximum: 500}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :note, {length: {allow_nil: true, maximum: 200}}
      validates_with_filter :note, {presence: {}}
      validates_with_filter :source, {length: {allow_nil: true, maximum: 20}}
      validates_with_filter :source, {presence: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
      validates_with_filter :user_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:user_id)
      validates_with_filter :user_id, {presence: {}}
    end

    def dbv_article_images_validations(enums: [])
      belongs_to_presence_validations_for([:article_id, :image_id, :position])
      belongs_to_uniqueness_validations_for([["article_id", "image_id"]])
      uniqueness_validations_for([["article_id", "image_id"]])
      validates_with_filter :article_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:article_id)
      validates_with_filter :article_id, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :credit_style, {length: {allow_nil: true, maximum: 20}}
      validates_with_filter :credit_style, {presence: {}}
      validates_with_filter :image_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:image_id)
      validates_with_filter :image_id, {presence: {}}
      validates_with_filter :paragraph, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:paragraph)
      validates_with_filter :placement, {length: {allow_nil: true, maximum: 20}}
      validates_with_filter :placement, {presence: {}}
      validates_with_filter :position, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:position)
      validates_with_filter :position, {presence: {}}
      validates_with_filter :size, {length: {allow_nil: true, maximum: 20}}
      validates_with_filter :size, {presence: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
      validates_with_filter :used, {inclusion: {in: [true, false], message: :blank}}
    end

    def dbv_articles_validations(enums: [])
      belongs_to_presence_validations_for([:columns, :created_by_id, :issue_id, :tightening])
      validates_with_filter :columns, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:columns)
      validates_with_filter :columns, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :created_by_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:created_by_id)
      validates_with_filter :created_by_id, {presence: {}}
      validates_with_filter :issue_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:issue_id)
      validates_with_filter :issue_id, {presence: {}}
      validates_with_filter :layout_style, {length: {allow_nil: true, maximum: 20}}
      validates_with_filter :layout_style, {presence: {}}
      validates_with_filter :page_from, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:page_from)
      validates_with_filter :page_position, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:page_position)
      validates_with_filter :page_to, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:page_to)
      validates_with_filter :short_name, {length: {allow_nil: true, maximum: 40}}
      validates_with_filter :tightening, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:tightening)
      validates_with_filter :tightening, {presence: {}}
      validates_with_filter :title, {length: {allow_nil: true, maximum: 200}}
      validates_with_filter :title, {presence: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
    end

    def dbv_image_versions_validations(enums: [])
      belongs_to_presence_validations_for([:height, :image_id, :user_id, :width])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :height, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:height)
      validates_with_filter :height, {presence: {}}
      validates_with_filter :image_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:image_id)
      validates_with_filter :image_id, {presence: {}}
      validates_with_filter :note, {length: {allow_nil: true, maximum: 200}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
      validates_with_filter :user_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:user_id)
      validates_with_filter :user_id, {presence: {}}
      validates_with_filter :width, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:width)
      validates_with_filter :width, {presence: {}}
    end

    def dbv_images_validations(enums: [])
      belongs_to_presence_validations_for([:article_id, :created_by_id])
      validates_with_filter :article_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:article_id)
      validates_with_filter :article_id, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :created_by_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:created_by_id)
      validates_with_filter :created_by_id, {presence: {}}
      validates_with_filter :photographer, {length: {allow_nil: true, maximum: 200}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
    end

    def dbv_issues_validations(enums: [])
      belongs_to_uniqueness_validations_for([["title"]])
      uniqueness_validations_for([["title"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :draft_generated_at, {date_time_in_db_range: {}}
      validates_with_filter :draft_requested_at, {date_time_in_db_range: {}}
      validates_with_filter :draft_warnings, {not_null: {}}
      validates_with_filter :published_on, {date_in_db_range: {}}
      validates_with_filter :title, {length: {allow_nil: true, maximum: 100}}
      validates_with_filter :title, {presence: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
    end

    def dbv_sessions_validations(enums: [])
      belongs_to_presence_validations_for([:user_id])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
      validates_with_filter :user_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:user_id)
      validates_with_filter :user_id, {presence: {}}
    end

    def dbv_solid_queue_batch_executions_validations(enums: [])
      belongs_to_presence_validations_for([:batch_id, :job_id])
      belongs_to_uniqueness_validations_for([["job_id"]])
      uniqueness_validations_for([["job_id"]])
      validates_with_filter :batch_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:batch_id)
      validates_with_filter :batch_id, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :job_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:job_id)
      validates_with_filter :job_id, {presence: {}}
    end

    def dbv_solid_queue_batches_validations(enums: [])
      belongs_to_presence_validations_for([:completed_jobs, :failed_jobs, :total_jobs])
      belongs_to_uniqueness_validations_for([["active_job_batch_id"]])
      uniqueness_validations_for([["active_job_batch_id"]])
      validates_with_filter :completed_jobs, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:completed_jobs)
      validates_with_filter :completed_jobs, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :enqueued_at, {date_time_in_db_range: {}}
      validates_with_filter :failed_at, {date_time_in_db_range: {}}
      validates_with_filter :failed_jobs, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:failed_jobs)
      validates_with_filter :failed_jobs, {presence: {}}
      validates_with_filter :finished_at, {date_time_in_db_range: {}}
      validates_with_filter :total_jobs, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:total_jobs)
      validates_with_filter :total_jobs, {presence: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
    end

    def dbv_solid_queue_blocked_executions_validations(enums: [])
      belongs_to_presence_validations_for([:job_id, :priority])
      belongs_to_uniqueness_validations_for([["job_id"]])
      uniqueness_validations_for([["job_id"]])
      validates_with_filter :concurrency_key, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :expires_at, {date_time_in_db_range: {}}
      validates_with_filter :expires_at, {presence: {}}
      validates_with_filter :job_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:job_id)
      validates_with_filter :job_id, {presence: {}}
      validates_with_filter :priority, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:priority)
      validates_with_filter :priority, {presence: {}}
      validates_with_filter :queue_name, {presence: {}}
    end

    def dbv_solid_queue_claimed_executions_validations(enums: [])
      belongs_to_presence_validations_for([:job_id])
      belongs_to_uniqueness_validations_for([["job_id"]])
      uniqueness_validations_for([["job_id"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :job_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:job_id)
      validates_with_filter :job_id, {presence: {}}
      validates_with_filter :process_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:process_id)
    end

    def dbv_solid_queue_failed_executions_validations(enums: [])
      belongs_to_presence_validations_for([:job_id])
      belongs_to_uniqueness_validations_for([["job_id"]])
      uniqueness_validations_for([["job_id"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :job_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:job_id)
      validates_with_filter :job_id, {presence: {}}
    end

    def dbv_solid_queue_jobs_validations(enums: [])
      belongs_to_presence_validations_for([:priority])
      validates_with_filter :batch_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:batch_id)
      validates_with_filter :class_name, {presence: {}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :finished_at, {date_time_in_db_range: {}}
      validates_with_filter :priority, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:priority)
      validates_with_filter :priority, {presence: {}}
      validates_with_filter :queue_name, {presence: {}}
      validates_with_filter :scheduled_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
    end

    def dbv_solid_queue_pauses_validations(enums: [])
      belongs_to_uniqueness_validations_for([["queue_name"]])
      uniqueness_validations_for([["queue_name"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :queue_name, {presence: {}}
    end

    def dbv_solid_queue_processes_validations(enums: [])
      belongs_to_presence_validations_for([:pid])
      belongs_to_uniqueness_validations_for([["name", "supervisor_id"]])
      uniqueness_validations_for([["name", "supervisor_id"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :kind, {presence: {}}
      validates_with_filter :last_heartbeat_at, {date_time_in_db_range: {}}
      validates_with_filter :last_heartbeat_at, {presence: {}}
      validates_with_filter :name, {presence: {}}
      validates_with_filter :pid, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:pid)
      validates_with_filter :pid, {presence: {}}
      validates_with_filter :supervisor_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:supervisor_id)
    end

    def dbv_solid_queue_ready_executions_validations(enums: [])
      belongs_to_presence_validations_for([:job_id, :priority])
      belongs_to_uniqueness_validations_for([["job_id"]])
      uniqueness_validations_for([["job_id"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :job_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:job_id)
      validates_with_filter :job_id, {presence: {}}
      validates_with_filter :priority, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:priority)
      validates_with_filter :priority, {presence: {}}
      validates_with_filter :queue_name, {presence: {}}
    end

    def dbv_solid_queue_recurring_executions_validations(enums: [])
      belongs_to_presence_validations_for([:job_id])
      belongs_to_uniqueness_validations_for([["job_id"], ["task_key", "run_at"]])
      uniqueness_validations_for([["job_id"], ["task_key", "run_at"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :job_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:job_id)
      validates_with_filter :job_id, {presence: {}}
      validates_with_filter :run_at, {date_time_in_db_range: {}}
      validates_with_filter :run_at, {presence: {}}
      validates_with_filter :task_key, {presence: {}}
    end

    def dbv_solid_queue_recurring_tasks_validations(enums: [])
      belongs_to_uniqueness_validations_for([["key"]])
      uniqueness_validations_for([["key"]])
      validates_with_filter :command, {length: {allow_nil: true, maximum: 2048}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :key, {presence: {}}
      validates_with_filter :priority, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:priority)
      validates_with_filter :schedule, {presence: {}}
      validates_with_filter :static, {inclusion: {in: [true, false], message: :blank}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
    end

    def dbv_solid_queue_scheduled_executions_validations(enums: [])
      belongs_to_presence_validations_for([:job_id, :priority])
      belongs_to_uniqueness_validations_for([["job_id"]])
      uniqueness_validations_for([["job_id"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :job_id, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -9223372036854775808, less_than: 9223372036854775808}} unless enums.include?(:job_id)
      validates_with_filter :job_id, {presence: {}}
      validates_with_filter :priority, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:priority)
      validates_with_filter :priority, {presence: {}}
      validates_with_filter :queue_name, {presence: {}}
      validates_with_filter :scheduled_at, {date_time_in_db_range: {}}
      validates_with_filter :scheduled_at, {presence: {}}
    end

    def dbv_solid_queue_semaphores_validations(enums: [])
      belongs_to_presence_validations_for([:value])
      belongs_to_uniqueness_validations_for([["key"]])
      uniqueness_validations_for([["key"]])
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :expires_at, {date_time_in_db_range: {}}
      validates_with_filter :expires_at, {presence: {}}
      validates_with_filter :key, {presence: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
      validates_with_filter :value, {numericality: {allow_nil: true, only_integer: true, greater_than_or_equal_to: -2147483648, less_than: 2147483648}} unless enums.include?(:value)
      validates_with_filter :value, {presence: {}}
    end

    def dbv_users_validations(enums: [])
      belongs_to_uniqueness_validations_for([["email_address"]])
      uniqueness_validations_for([["email_address"]])
      validates_with_filter :active, {inclusion: {in: [true, false], message: :blank}}
      validates_with_filter :admin, {inclusion: {in: [true, false], message: :blank}}
      validates_with_filter :created_at, {date_time_in_db_range: {}}
      validates_with_filter :created_at, {presence: {}}
      validates_with_filter :email_address, {length: {allow_nil: true, maximum: 200}}
      validates_with_filter :email_address, {presence: {}}
      validates_with_filter :name, {length: {allow_nil: true, maximum: 100}}
      validates_with_filter :name, {presence: {}}
      validates_with_filter :password_digest, {presence: {}}
      validates_with_filter :updated_at, {date_time_in_db_range: {}}
      validates_with_filter :updated_at, {presence: {}}
    end

    def validates_with_filter(attribute, options)
      return if attribute.to_sym.in?(schema_validations_excluded_columns)

      validates attribute, options
    end

    def belongs_to_presence_validations_for(not_null_columns)
      reflect_on_all_associations(:belongs_to).each do |association|
        if not_null_columns.include?(association.foreign_key.to_sym)
          validates association.name, presence: true
          schema_validations_excluded_columns.push(association.foreign_key.to_sym)
        end
      end
    end

    def bad_uniqueness_validations_for(unique_indexes)
      unique_indexes.each do |names|
        names.each do |name|
          next if name.to_sym.in?(schema_validations_excluded_columns)
          next unless defined?(Rails::Railtie)
          next unless Rails.env.development? || Rails.env.test?

          raise "Unique index with where clause is outside the scope of this gem.\n\n" \
                "You can exclude this column: `schema_validations exclude: [:#{name}]`"
        end
      end
    end

    def belongs_to_uniqueness_validations_for(unique_indexes)
      reflect_on_all_associations(:belongs_to).each do |association|
        dbv_uniqueness_validations_for(unique_indexes, foreign_key: association.foreign_key.to_s,
                                                       column: association.name)
      end
    end

    def uniqueness_validations_for(unique_indexes)
      unique_indexes.each do |names|
        names.each do |name|
          dbv_uniqueness_validations_for(unique_indexes, foreign_key: name, column: name)
        end
      end
    end

    def dbv_uniqueness_validations_for(unique_indexes, foreign_key:, column:)
      unique_indexes.each do |names|
        next unless foreign_key.in?(names)
        next if column.to_sym.in?(schema_validations_excluded_columns)

        scope = (names - [foreign_key]).map(&:to_sym)
        options = { allow_nil: true }
        options[:scope] = scope if scope.any?
        options[:if] = (proc do |record|
          if scope.all? { |scope_sym| record.public_send(:"#{scope_sym}?") }
            record.public_send(:"#{foreign_key}_changed?")
          else
            false
          end
        end)

        validates column, uniqueness: options
      end
    end
  end

  class DateTimeInDbRangeValidator < ActiveModel::EachValidator
    def validate_each(record, attr_name, value)
      return if value.nil?
      return unless value.is_a?(DateTime) || value.is_a?(Time)
      return if value.year.between?(-4711, 294_275) # see https://www.postgresql.org/docs/9.3/datatype-datetime.html

      record.errors.add(attr_name, :invalid)
    end
  end

  class DateInDbRangeValidator < ActiveModel::EachValidator
    def validate_each(record, attr_name, value)
      return if value.nil?
      return unless value.is_a?(Date)
      return if value.year.between?(-4711, 5_874_896) # see https://www.postgresql.org/docs/9.3/datatype-datetime.html

      record.errors.add(attr_name, :invalid)
    end
  end

  # Like presence, but accepts blank values like an empty hash or array
  class NotNullValidator < ActiveModel::EachValidator
    def validate_each(record, attr_name, value)
      record.errors.add(attr_name, :blank) if value.nil?
    end
  end
end
