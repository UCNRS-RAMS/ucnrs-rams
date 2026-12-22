# frozen_string_literal: true

class ReservePersonnelForm
  include ActiveModel::Model

  def model_name
    ActiveModel::Name.new(ReservePersonnel)
  end

  def initialize(reserve_personnel: nil, params: {})
    @reserve_personnel = reserve_personnel || ReservePersonnel.new
    default_new_administrator_to_lead_reviewer
    assign(params)
  end

  attr_reader :reserve_personnel
  delegate :valid?, :validate, :errors, to: :reserve_personnel
  delegate_missing_to :reserve_personnel

  def save
    begin
      reserve_personnel.save!
      true
    rescue ActiveRecord::RecordInvalid => e
      copy_errors_to_self
      Rails.logger.error(e)
      false
    end
  end

  private

  # The staff form has no Role field, so everyone added through it is an
  # Administrator (the column default) and starts as a lead reviewer. This
  # runs before the params so an unticked checkbox still wins. On a reserve
  # with leads off the checkbox is hidden and the flag is saved as true
  # without being shown, the same as the migration's backfill.
  def default_new_administrator_to_lead_reviewer
    return unless reserve_personnel.new_record? && reserve_personnel.role == "Administrator"

    reserve_personnel.review_publication_leads = true
  end

  def assign(params)
    params.each do |key, value|
      self.send("#{key}=", value)
    end
  end

  def copy_errors_to_self
    errors[:user].each { |error| errors.add(:full_name, error) }
  end
end
