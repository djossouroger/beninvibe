import 'dart:math' as math;

/// Centralise les scores intelligents de BVibe.
///
/// Le service est volontairement sans dependance Flutter/Firebase pour pouvoir
/// etre utilise depuis les repositories, Cloud Functions ou tests unitaires.
class BvibeIntelligenceScoring {
  const BvibeIntelligenceScoring();

  double videoRelevanceScore(VideoScoringSignals signals) {
    final engagement = signals.fullViews * 10 +
        signals.likes * 20 +
        signals.comments * 30 +
        signals.shares * 50 +
        signals.saves * 40 -
        signals.quickSkips * 15;

    final watchQuality = _boundedRatio(signals.averageWatchRatio) * 35;
    final creatorAffinity = _boundedRatio(signals.creatorAffinity) * 25;
    final languageAffinity = _boundedRatio(signals.languageAffinity) * 20;
    final geoAffinity = _boundedRatio(signals.geoAffinity) * 15;
    final freshness =
        _freshnessBoost(signals.ageInHours, halfLifeHours: 36) * 30;

    return _nonNegative(
      engagement +
          watchQuality +
          creatorAffinity +
          languageAffinity +
          geoAffinity +
          freshness,
    );
  }

  double adRelevanceScore(AdScoringSignals signals) {
    final distancePenalty = math.min(signals.distanceKm, 100) * 1.8;
    final popularity =
        signals.clicks * 8 + signals.contacts * 25 + signals.saves * 18;
    final quality = _boundedRatio(signals.clickThroughRate) * 45;
    final userAffinity = _boundedRatio(signals.categoryAffinity) * 35 +
        _boundedRatio(signals.languageAffinity) * 20;
    final freshness =
        _freshnessBoost(signals.ageInHours, halfLifeHours: 72) * 25;

    return _nonNegative(
        popularity + quality + userAffinity + freshness - distancePenalty);
  }

  double languageScore(LanguageScoringSignals signals) {
    final activity = signals.translations * 2.5 +
        signals.activeUsers * 4 +
        signals.contents * 3 +
        signals.contributors * 5;
    final quality = _boundedRatio(signals.communityRating / 5) * 100;
    final growth = _boundedRatio(signals.weeklyGrowthRate) * 80;
    final engagement = _boundedRatio(signals.engagementRate) * 70;

    return _scaleToTen(
        activity * 0.35 + quality * 0.25 + growth * 0.2 + engagement * 0.2);
  }

  int contributorPoints(ContributorScoringSignals signals) {
    return signals.translationsAdded * 10 +
        signals.validatedCorrections * 20 +
        signals.localAudiosAdded * 40 +
        signals.popularContributions * 50;
  }

  ContributorLevel contributorLevel(int points) {
    if (points >= 10000) return ContributorLevel.bvibeLegend;
    if (points >= 5000) return ContributorLevel.bvibeAmbassador;
    if (points >= 2500) return ContributorLevel.culturalGuardian;
    if (points >= 1000) return ContributorLevel.silverTranslator;
    return ContributorLevel.bronzeTranslator;
  }

  static double _boundedRatio(double value) {
    if (value.isNaN || value.isInfinite) return 0;
    return value.clamp(0, 1).toDouble();
  }

  static double _nonNegative(num value) => math.max(0, value.toDouble());

  static double _scaleToTen(num value) {
    return (value / 100).clamp(0, 10).toDouble();
  }

  static double _freshnessBoost(int ageInHours, {required int halfLifeHours}) {
    if (ageInHours <= 0) return 1;
    return math.pow(0.5, ageInHours / halfLifeHours).toDouble();
  }
}

class VideoScoringSignals {
  const VideoScoringSignals({
    this.fullViews = 0,
    this.likes = 0,
    this.comments = 0,
    this.shares = 0,
    this.saves = 0,
    this.quickSkips = 0,
    this.averageWatchRatio = 0,
    this.creatorAffinity = 0,
    this.languageAffinity = 0,
    this.geoAffinity = 0,
    this.ageInHours = 0,
  });

  final int fullViews;
  final int likes;
  final int comments;
  final int shares;
  final int saves;
  final int quickSkips;
  final double averageWatchRatio;
  final double creatorAffinity;
  final double languageAffinity;
  final double geoAffinity;
  final int ageInHours;
}

class AdScoringSignals {
  const AdScoringSignals({
    this.distanceKm = 0,
    this.clicks = 0,
    this.contacts = 0,
    this.saves = 0,
    this.clickThroughRate = 0,
    this.categoryAffinity = 0,
    this.languageAffinity = 0,
    this.ageInHours = 0,
  });

  final double distanceKm;
  final int clicks;
  final int contacts;
  final int saves;
  final double clickThroughRate;
  final double categoryAffinity;
  final double languageAffinity;
  final int ageInHours;
}

class LanguageScoringSignals {
  const LanguageScoringSignals({
    this.contributors = 0,
    this.translations = 0,
    this.activeUsers = 0,
    this.contents = 0,
    this.weeklyGrowthRate = 0,
    this.communityRating = 0,
    this.engagementRate = 0,
  });

  final int contributors;
  final int translations;
  final int activeUsers;
  final int contents;
  final double weeklyGrowthRate;
  final double communityRating;
  final double engagementRate;
}

class ContributorScoringSignals {
  const ContributorScoringSignals({
    this.translationsAdded = 0,
    this.validatedCorrections = 0,
    this.localAudiosAdded = 0,
    this.popularContributions = 0,
  });

  final int translationsAdded;
  final int validatedCorrections;
  final int localAudiosAdded;
  final int popularContributions;
}

enum ContributorLevel {
  bronzeTranslator,
  silverTranslator,
  culturalGuardian,
  bvibeAmbassador,
  bvibeLegend,
}

extension ContributorLevelLabel on ContributorLevel {
  String get label {
    switch (this) {
      case ContributorLevel.bronzeTranslator:
        return 'Traducteur Bronze';
      case ContributorLevel.silverTranslator:
        return 'Traducteur Argent';
      case ContributorLevel.culturalGuardian:
        return 'Gardien Culturel';
      case ContributorLevel.bvibeAmbassador:
        return 'Ambassadeur BVibe';
      case ContributorLevel.bvibeLegend:
        return 'Legende BVibe';
    }
  }
}
