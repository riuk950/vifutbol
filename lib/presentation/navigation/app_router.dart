import 'package:fluro/fluro.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vifutbol/domain/entities/app_shell_section.dart';
import 'package:vifutbol/domain/entities/championship_match.dart';
import 'package:vifutbol/domain/entities/championship_tournament.dart';
import 'package:vifutbol/domain/entities/player_dossier.dart';
import 'package:vifutbol/domain/entities/tournament_team.dart';
import 'package:vifutbol/presentation/auth/auth_gate.dart';
import 'package:vifutbol/presentation/auth/role_onboarding_screen.dart';
import 'package:vifutbol/presentation/auth/welcome_auth_screen.dart';
import 'package:vifutbol/presentation/directories/competitions_directory_screen.dart';
import 'package:vifutbol/presentation/tournaments/competition_detail_screen.dart';
import 'package:vifutbol/presentation/directories/players_directory_screen.dart';
import 'package:vifutbol/presentation/players/player_dossier_detail_screen.dart';
import 'package:vifutbol/presentation/directories/teams_directory_screen.dart';
import 'package:vifutbol/presentation/matches/digital_match_report_screen.dart';
import 'package:vifutbol/presentation/panel/panel_screen.dart';
import 'package:vifutbol/presentation/shell/app_shell_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/coach_personal_data_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/coach_personal_data_summary_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/organizer_personal_data_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/organizer_personal_data_summary_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/player_personal_data_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/player_personal_data_summary_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/player_team_requests_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/profile_faq_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/profile_legal_document_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/referee_personal_data_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/fan_profile_completion_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/referee_personal_data_summary_screen.dart';
import 'package:vifutbol/presentation/shell/tabs/venues_tab_view.dart';
import 'package:vifutbol/presentation/teams/coach_lineup_tracking_screen.dart';
import 'package:vifutbol/presentation/teams/create_team_screen.dart';
import 'package:vifutbol/presentation/teams/team_detail_screen.dart';
import 'package:vifutbol/presentation/teams/team_roster_detail_screen.dart';
import 'package:vifutbol/presentation/tournaments/tournament_form_screen.dart';
import 'package:vifutbol/presentation/venues/venue_form_screen.dart';

/// Fluro router configuration for App Shell navigation.
class AppRouter {
  static final FluroRouter router = FluroRouter();
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  static bool _isConfigured = false;

  static Widget _smoothSlideFadeTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final slide = Tween<Offset>(
      begin: const Offset(0.12, 0),
      end: Offset.zero,
    ).animate(curved);

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: slide,
        child: RepaintBoundary(child: child),
      ),
    );
  }

  static void setupRouter() {
    if (_isConfigured) {
      return;
    }
    _isConfigured = true;
    final rootHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const AuthGate();
      },
    );

    final authHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const WelcomeAuthScreen();
      },
    );

    final onboardingHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const RoleOnboardingScreen();
      },
    );

    final shellHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const AppShellScreen();
      },
    );

    final matchesHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const AppShellScreen(initialSection: AppShellSection.matches);
      },
    );

    final exploreHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        // Safe redirect: Explore is temporarily hidden, fallback to Matches per HU 12.1
        return const AppShellScreen(initialSection: AppShellSection.matches);
      },
    );

    final panelHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const PanelScreen();
      },
    );

    final newsHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const AppShellScreen(initialSection: AppShellSection.news);
      },
    );

    final favoritesHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const AppShellScreen(initialSection: AppShellSection.favorites);
      },
    );

    final competitionsHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const CompetitionsDirectoryScreen();
      },
    );

    final competitionDetailHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        final id = params['id']?.first ?? '';
        return CompetitionDetailScreen(tournamentId: id);
      },
    );

    final teamsHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const TeamsDirectoryScreen();
      },
    );

    final teamDetailHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        final id = params['id']?.first ?? '';
        return TeamDetailScreen(teamId: id);
      },
    );

    final playersHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const PlayersDirectoryScreen();
      },
    );

    final venuesHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return Scaffold(
          appBar: AppBar(title: const Text('Sedes Deportivas')),
          body: const VenuesTabView(),
        );
      },
    );

    final profileHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const AppShellScreen(initialSection: AppShellSection.profile);
      },
    );

    final venueFormHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const VenueFormScreen();
      },
    );

    final tournamentFormHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        final args = context?.settings?.arguments;
        final initialTournament = args is ChampionshipTournament ? args : null;
        return TournamentFormScreen(initialTournament: initialTournament);
      },
    );

    final teamRosterDetailHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const TeamRosterDetailScreen();
      },
    );

    final teamLineupTrackingHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const CoachLineupTrackingScreen();
      },
    );

    final matchReportHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        final args = context?.settings?.arguments;
        final match = args is ChampionshipMatch ? args : null;
        return DigitalMatchReportScreen(initialMatch: match);
      },
    );

    final playerTeamRequestsHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const PlayerTeamRequestsScreen();
      },
    );

    final playerPersonalDataHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const PlayerPersonalDataScreen();
      },
    );

    final playerPersonalDataSummaryHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const PlayerPersonalDataSummaryScreen();
      },
    );

    final profileTermsHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const ProfileLegalDocumentScreen(
          type: ProfileLegalDocumentType.terms,
        );
      },
    );

    final profilePrivacyPolicyHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const ProfileLegalDocumentScreen(
          type: ProfileLegalDocumentType.privacyPolicy,
        );
      },
    );

    final profileFaqHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const ProfileFaqScreen();
      },
    );

    final refereePersonalDataHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const RefereePersonalDataScreen();
      },
    );

    final refereePersonalDataSummaryHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const RefereePersonalDataSummaryScreen();
      },
    );

    final coachPersonalDataHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const CoachPersonalDataScreen();
      },
    );

    final coachPersonalDataSummaryHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const CoachPersonalDataSummaryScreen();
      },
    );

    final organizerPersonalDataHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const OrganizerPersonalDataScreen();
      },
    );

    final organizerPersonalDataSummaryHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const OrganizerPersonalDataSummaryScreen();
      },
    );

    final fanProfileHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const FanProfileCompletionScreen();
      },
    );

    final createTeamHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        return const CreateTeamScreen();
      },
    );

    final editTeamHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        final args = context != null ? ModalRoute.of(context)?.settings.arguments : null;
        return CreateTeamScreen(
          initialTeam: args is TournamentTeam ? args : null,
        );
      },
    );

    final playerDossierHandler = Handler(
      handlerFunc: (BuildContext? context, Map<String, List<String>> params) {
        final args = context != null ? ModalRoute.of(context)?.settings.arguments : null;
        if (args is PlayerDossier) {
          return PlayerDossierDetailScreen(initialDossier: args);
        }
        return const PlayersDirectoryScreen();
      },
    );

    router.define(
      '/',
      handler: rootHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/auth',
      handler: authHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/onboarding',
      handler: onboardingHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/shell',
      handler: shellHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/matches',
      handler: matchesHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/matchday',
      handler: matchesHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/explore',
      handler: exploreHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/standings',
      handler: exploreHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/news',
      handler: newsHandler,
      transitionType: TransitionType.fadeIn,
    );

    router.define(
      '/favorites',
      handler: favoritesHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/panel',
      handler: panelHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/competitions',
      handler: competitionsHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/competitions/:id',
      handler: competitionDetailHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/teams',
      handler: teamsHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/teams/create',
      handler: createTeamHandler,
      transitionType: TransitionType.custom,
      transitionBuilder: _smoothSlideFadeTransition,
      transitionDuration: const Duration(milliseconds: 260),
    );
    router.define(
      '/teams/edit',
      handler: editTeamHandler,
      transitionType: TransitionType.custom,
      transitionBuilder: _smoothSlideFadeTransition,
      transitionDuration: const Duration(milliseconds: 260),
    );
    router.define(
      '/teams/:id',
      handler: teamDetailHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/players',
      handler: playersHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/players/dossier',
      handler: playerDossierHandler,
      transitionType: TransitionType.custom,
      transitionBuilder: _smoothSlideFadeTransition,
      transitionDuration: const Duration(milliseconds: 260),
    );
    router.define(
      '/venues',
      handler: venuesHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile',
      handler: profileHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/venues/form',
      handler: venueFormHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/tournaments/form',
      handler: tournamentFormHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/tournaments/teams/detail',
      handler: teamRosterDetailHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/tournaments/teams/lineup',
      handler: teamLineupTrackingHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/matches/report',
      handler: matchReportHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/team-requests',
      handler: playerTeamRequestsHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/personal-data',
      handler: playerPersonalDataHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/personal-data/summary',
      handler: playerPersonalDataSummaryHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/terms',
      handler: profileTermsHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/profile/privacy-policy',
      handler: profilePrivacyPolicyHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/profile/faq',
      handler: profileFaqHandler,
      transitionType: TransitionType.native,
    );
    router.define(
      '/profile/referee-personal-data',
      handler: refereePersonalDataHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/referee-personal-data/summary',
      handler: refereePersonalDataSummaryHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/coach-personal-data',
      handler: coachPersonalDataHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/coach-personal-data/summary',
      handler: coachPersonalDataSummaryHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/organizer-personal-data',
      handler: organizerPersonalDataHandler,
      transitionType: TransitionType.fadeIn,
    );
    router.define(
      '/profile/organizer-personal-data/summary',
      handler: organizerPersonalDataSummaryHandler,
      transitionType: TransitionType.fadeIn,
    );

    router.define(
      '/profile/fan-profile',
      handler: fanProfileHandler,
      transitionType: TransitionType.fadeIn,
    );
  }
}
