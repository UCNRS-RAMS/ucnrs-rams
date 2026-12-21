# frozen_string_literal: true

# The types of output a reserve reviews on Part 5, ticked in Reserve Info
# (spec §9.6). The choice applies to everyone at the reserve.
class PublicationLeadSettingsForm
  include ActiveModel::Model

  attr_reader :reserve, :user, :kind_groups

  validate :at_least_one_kind_group

  def initialize(reserve:, user:, params: {})
    @reserve = reserve
    @user = user
    @kind_groups = PublicationLeads::KindGroups.shown_at(reserve)
    super(params)
  end

  def kind_groups=(keys)
    @kind_groups = PublicationLeads::KindGroups::KEYS & Array(keys)
  end

  def save
    return false unless valid?

    hidden_before = reserve.publication_lead_excluded_kinds
    hidden_after = PublicationLeads::KindGroups::KEYS - kind_groups
    return true if hidden_before == hidden_after

    reserve.transaction do
      reserve.publication_lead_excluded_kinds = hidden_after
      # Gaps in the reserve's other details, such as a missing country,
      # shouldn't stop this choice from saving.
      reserve.save!(validate: false)
      log!(hidden_before, hidden_after)
    end
    true
  end

  private

  def at_least_one_kind_group
    errors.add(:base, :no_kind_groups) if kind_groups.empty?
  end

  def log!(hidden_before, hidden_after)
    action = "publication_lead_settings_updated"
    Log.create!(
      action: action,
      record: reserve,
      reserve: reserve,
      user: user,
      metadata: { hidden_before: hidden_before, hidden_after: hidden_after }.to_json,
      log: "#{user.full_name}: #{action.humanize} on #{Time.current}",
    )
  end
end
