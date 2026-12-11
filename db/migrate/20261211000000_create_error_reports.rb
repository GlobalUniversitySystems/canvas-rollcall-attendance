class CreateErrorReports < ActiveRecord::Migration[7.0]
  def change
    create_table :error_reports do |t|
      t.string :category     # "reports#create"
      t.string :request_id
      t.text   :message      # "ExceptionClass: message"
      t.text   :backtrace
      t.timestamps
    end
    add_index :error_reports, :created_at
  end
end
