# frozen_string_literal: true

class Ability
  include CanCan::Ability

  def initialize(user)
    return if user.blank? || !user.active?

    if user.admin?
      can :manage, :all
      cannot :destroy, :all
      return
    end

    # Vorerst sehen und bearbeiten alle Redakteure alles. Gelöscht wird nichts.
    can %i[read create update], Issue
    can %i[read create update], Article
    can %i[read create], ArticleFile
    can %i[read create update], Image
    can %i[read create], ImageVersion
    can :change_password, User, id: user.id
  end
end
