# frozen_string_literal: true

class Ability
  include CanCan::Ability

  def initialize(user)
    alias_action :move, to: :update
    return if user.blank? || !user.active?

    if user.admin?
      can :manage, :all
      cannot :destroy, :all
      can :destroy, ArticleImage # nur die Verwendung eines Bildes in einem anderen Artikel, nicht das Bild
      return
    end

    # Vorerst sehen und bearbeiten alle Redakteure alles. Gelöscht wird nichts.
    can %i[read create update], Issue
    can %i[read create update], Article
    can %i[read create], ArticleFile
    can %i[read create update], Image
    can %i[read create], ImageVersion
    can %i[create update destroy], ArticleImage
    can :change_password, User, id: user.id
  end
end
