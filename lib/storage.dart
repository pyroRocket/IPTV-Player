import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'playback.dart';
import 'sports/espn.dart';

/// Saved logins, favorites and last-watched channel, stored on this device only.
class Storage {
  Storage._(this._prefs);
  final SharedPreferences _prefs;

  static Future<Storage> open() async => Storage._(await SharedPreferences.getInstance());

  List<Profile> get profiles {
    try {
      final list = jsonDecode(_prefs.getString('profiles') ?? '[]') as List;
      return list.map((e) => Profile.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  /// Saves [p] as the most recently used profile.
  Future<void> saveProfile(Profile p) async {
    final list = profiles.where((x) => x.id != p.id).toList()..insert(0, p);
    await _prefs.setString('profiles', jsonEncode(list.map((e) => e.toJson()).toList()));
    await _prefs.setString('lastProfile', p.id);
  }

  /// Replaces a saved account with edited details. Favorites move with it
  /// even if the server or username (and so the account's id) changed.
  Future<void> replaceProfile(Profile old, Profile updated) async {
    if (old.id != updated.id) {
      final favs = favorites(old);
      if (favs.isNotEmpty) await setFavorites(updated, {...favorites(updated), ...favs});
      await _prefs.remove('fav|${old.id}');
    }
    final list = profiles.where((x) => x.id != old.id && x.id != updated.id).toList()..insert(0, updated);
    await _prefs.setString('profiles', jsonEncode(list.map((e) => e.toJson()).toList()));
    await _prefs.setString('lastProfile', updated.id);
  }

  Future<void> removeProfile(Profile p) async {
    final list = profiles.where((x) => x.id != p.id).toList();
    await _prefs.setString('profiles', jsonEncode(list.map((e) => e.toJson()).toList()));
    await _prefs.remove('fav|${p.id}');
    if (_prefs.getString('lastProfile') == p.id) await _prefs.remove('lastProfile');
  }

  /// The profile to auto-connect on launch, if the user didn't sign out.
  Profile? get lastProfile {
    final id = _prefs.getString('lastProfile');
    if (id == null) return null;
    for (final p in profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> clearLastProfile() => _prefs.remove('lastProfile');

  Set<String> favorites(Profile p) => (_prefs.getStringList('fav|${p.id}') ?? const []).toSet();

  Future<void> setFavorites(Profile p, Set<String> keys) =>
      _prefs.setStringList('fav|${p.id}', keys.toList());

  PlaybackSettings get playback => PlaybackSettings.load(_prefs);
  Future<void> setPlayback(PlaybackSettings s) => s.save(_prefs);

  /// Whether the guide shows its preview pane.
  bool get guidePreview => _prefs.getBool('guidePreview') ?? true;
  Future<void> setGuidePreview(bool v) => _prefs.setBool('guidePreview', v);

  // ---- Sports Zone ----
  /// Chosen sports, e.g. ["Soccer", "Basketball"]. All their competitions
  /// are included unless narrowed in [sportsLeagueFilter].
  List<String> get sportsSelected => _prefs.getStringList('sports.sports') ?? const ['Soccer'];
  Future<void> setSportsSelected(List<String> sports) => _prefs.setStringList('sports.sports', sports);

  /// Optional per-sport list of competition paths. Missing sport = all competitions.
  Map<String, List<String>> get sportsLeagueFilter {
    try {
      final m = jsonDecode(_prefs.getString('sports.leagueFilter') ?? '{}') as Map;
      return {for (final e in m.entries) '${e.key}': List<String>.from(e.value as List)};
    } catch (_) {
      return {};
    }
  }

  Future<void> setSportsLeagueFilter(Map<String, List<String>> f) =>
      _prefs.setString('sports.leagueFilter', jsonEncode(f));

  List<Team> get sportsTeams {
    try {
      final list = jsonDecode(_prefs.getString('sports.teams') ?? '[]') as List;
      return list.map((e) => Team.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> setSportsTeams(List<Team> teams) =>
      _prefs.setString('sports.teams', jsonEncode(teams.map((t) => t.toJson()).toList()));

  bool get sportsTeamsOnly => _prefs.getBool('sports.teamsOnly') ?? false;
  Future<void> setSportsTeamsOnly(bool v) => _prefs.setBool('sports.teamsOnly', v);

  /// Display size (text and row scale), see ui/display.dart.
  double get displayScale => _prefs.getDouble('ui.scale') ?? 1.0;
  Future<void> setDisplayScale(double v) => _prefs.setDouble('ui.scale', v);

  /// Whether the channel list shows a preview pane on wide screens.
  bool get listPreview => _prefs.getBool('listPreview') ?? true;
  Future<void> setListPreview(bool v) => _prefs.setBool('listPreview', v);
}
