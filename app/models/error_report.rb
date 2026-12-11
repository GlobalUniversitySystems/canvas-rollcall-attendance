class ErrorReport < ActiveRecord::Base
  def self.record(error, category: nil, request_id: nil)
    create!(
      category: category,
      request_id: request_id,
      message: "#{error.class}: #{error.message}".truncate(5_000),
      backtrace: Array(error.backtrace).first(30).join("\n")
    )
  rescue StandardError => e
    Rails.logger.error("ErrorReport.record failed: #{e.class}: #{e.message}")
  end
end
