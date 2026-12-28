class Log < ApplicationRecord
  ACTIONS = {
    submitted: "submitted",
    updated: "updated",
    created: "created",
    added: "added",
    sent: "sent",
    cancelled: "cancelled",
    deleted: "deleted",
  }.freeze

  belongs_to :record, polymorphic: true
  belongs_to :record_about, polymorphic: true, optional: true
  belongs_to :user, optional: true
  belongs_to :reserve, optional: true

  scope :about_visits, ->(visit_ids) {
    where(record_type: "Project", record_about_type: "Visit", record_about_id: visit_ids)
  }
end
