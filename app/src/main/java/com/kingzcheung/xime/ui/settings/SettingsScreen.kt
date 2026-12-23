package com.kingzcheung.xime.ui.settings

import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.activity.compose.BackHandler
import androidx.activity.compose.LocalOnBackPressedDispatcherOwner
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.kingzcheung.xime.ui.common.menuSwipeBack

data class SettingsNavigationRequest(val route: String, val id: Int)

@Composable
fun SettingsScreen(
    initialRoute: String? = null,
    initialPluginId: String? = null,
    initialPluginSettings: Boolean = false,
    onThemeChanged: () -> Unit = {},
    onWizardBack: () -> Unit = {},
    navigationRequest: SettingsNavigationRequest? = null,
    standaloneRoute: Boolean = false,
) {
    val navController = rememberNavController()
    val startDestination = if (initialRoute == "manage_dict") SettingsRoutes.Dictionary
    else if (initialRoute == "schema") SettingsRoutes.Schema
    else SettingsRoutes.Main

    LaunchedEffect(initialRoute) {
        val route = if (initialRoute == "model_management") SettingsRoutes.ModelLocal else initialRoute
        if (route != null && route !in setOf(SettingsRoutes.Main, "manage_dict", SettingsRoutes.Schema)) {
            runCatching {
                navController.navigate(route) {
                    launchSingleTop = true
                    if (standaloneRoute) {
                        popUpTo(navController.graph.startDestinationId) { inclusive = true }
                    }
                }
            }
        }
    }

    LaunchedEffect(navigationRequest) {
        val request = navigationRequest ?: return@LaunchedEffect
        val destination = when (request.route) {
            "manage_dict" -> SettingsRoutes.Dictionary
            "model_management" -> SettingsRoutes.ModelLocal
            else -> request.route
        }
        if (destination == SettingsRoutes.Main) {
            if (navController.graph.startDestinationRoute == SettingsRoutes.Main) {
                navController.popBackStack(navController.graph.startDestinationId, inclusive = false)
            } else runCatching {
                navController.navigate(SettingsRoutes.Main) {
                    popUpTo(navController.graph.id) { inclusive = true }
                    launchSingleTop = true
                }
            }
        } else if (navController.currentDestination?.route != destination) {
            runCatching {
                navController.navigate(destination) {
                    popUpTo(navController.graph.startDestinationId) { inclusive = standaloneRoute }
                    launchSingleTop = true
                }
            }
        }
    }

    val motion = rememberSettingsMotionEnabled()
    val entry by navController.currentBackStackEntryAsState()
    val back = LocalOnBackPressedDispatcherOwner.current?.onBackPressedDispatcher
    val context = androidx.compose.ui.platform.LocalContext.current
    val goBack: () -> Unit = {
        if (!navController.popBackStack() && standaloneRoute) {
            (context as? android.app.Activity)?.finish()
        }
    }
    val jump: (SettingsSearchEntry) -> Unit = { target ->
        SettingsSearchFocus.open(target)
        val current = navController.currentBackStackEntry
        if (!settingsPageMatches(current?.destination?.route, { current?.arguments?.getString(it) }, target.target)) {
            runCatching { navController.navigate(target.target) }
        }
    }
    androidx.compose.runtime.CompositionLocalProvider(LocalSettingsJump provides jump) {
        NavHost(
            navController = navController,
            startDestination = startDestination,
            modifier = Modifier.menuSwipeBack(entry, if (back != null && entry != null && entry?.destination?.route != SettingsRoutes.Main) {
                { if (back.hasEnabledCallbacks()) back.onBackPressed() }
            } else null),
            enterTransition = { if (motion) SettingsPageMotion.enter else EnterTransition.None },
            exitTransition = { if (motion) SettingsPageMotion.exit else ExitTransition.None },
            popEnterTransition = { if (motion) SettingsPageMotion.popEnter else EnterTransition.None },
            popExitTransition = { if (motion) SettingsPageMotion.popExit else ExitTransition.None },
        ) {
            composable(SettingsRoutes.Main) {
                androidx.compose.runtime.CompositionLocalProvider(LocalSettingsSearchAnchors provides false) {
                    SettingsMainContent(
                        onNavigateToLanguages = { navController.navigate("languages") },
                        onNavigateToSchema = { navController.navigate(SettingsRoutes.Schema) },
                        onNavigateToTheme = { navController.navigate(SettingsRoutes.Theme) },
                        onNavigateToLayoutDisplay = { navController.navigate(SettingsRoutes.LayoutDisplay) },
                        onNavigateToKeyEffect = { navController.navigate(SettingsRoutes.KeyEffect) },
                        onNavigateToDictionary = { navController.navigate(SettingsRoutes.Dictionary) },
                        onNavigateToModelLocal = { navController.navigate(SettingsRoutes.ModelLocal) },
                        onNavigateToSmartPrediction = { navController.navigate(SettingsRoutes.SmartPrediction) },
                        onNavigateToSpeechToText = { navController.navigate(SettingsRoutes.SpeechToText) },
                        onNavigateToAbout = { navController.navigate(SettingsRoutes.About) },
                        onNavigateToClipboard = { navController.navigate(SettingsRoutes.ClipboardPanel) },
                        onNavigateToBackup = { navController.navigate(SettingsRoutes.Backup) },
                        onNavigateToRoute = { navController.navigate(it) },
                        onOpenFlutterSettings = {
                            context.startActivity(
                                android.content.Intent(context, FlutterSettingsActivity::class.java)
                            )
                        },
                    )
                }
            }
            composable(SettingsRoutes.TypingStats) { TypingStatsScreen { goBack() } }
            composable("languages") {
                LanguageSettingsContent(
                    onBack = { goBack() },
                    onOpenSchemaResources = { navController.navigate(SettingsRoutes.Schema) },
                    onImportSchema = { navController.navigate(SettingsRoutes.SchemaImport) },
                    onOpenDoublePinyin = { navController.navigate(SettingsRoutes.DoublePinyin) },
                    onOpenAuxCode = {},
                    onOpenChineseInput = { navController.navigate(SettingsRoutes.ChineseInput) },
                    onOpenEnglishInput = { navController.navigate(SettingsRoutes.EnglishInput) },
                    onOpenJapaneseInput = { navController.navigate(SettingsRoutes.JapaneseInput) },
                )
            }
            composable(SettingsRoutes.ChineseInput) { ChineseInputSettingsContent { goBack() } }
            composable(SettingsRoutes.EnglishInput) { EnglishInputSettingsContent { goBack() } }
            composable(SettingsRoutes.JapaneseInput) {
                JapaneseInputSettingsContent(
                    onBack = { goBack() },
                    onOpenLookup = { navController.navigate(SettingsRoutes.Dictionary) },
                )
            }
            composable(SettingsRoutes.DoublePinyin) { DoublePinyinSettingsContent { goBack() } }
            composable(SettingsRoutes.Schema) {
                val leaveSchema = {
                    if (initialRoute == "schema") {
                        if (standaloneRoute) {
                            (context as? android.app.Activity)?.finish()
                        } else {
                            navController.navigate(SettingsRoutes.Main) {
                                popUpTo(navController.graph.id) { inclusive = true }
                            }
                        }
                    } else goBack()
                    onWizardBack()
                }
                BackHandler(enabled = initialRoute == "schema", onBack = leaveSchema)
                SchemaSettingsContent(
                    onBack = leaveSchema,
                    onNavigateToRimeFileBrowser = {},
                )
            }
            composable(SettingsRoutes.SchemaImport) {
                SchemaSettingsContent(
                    onBack = { goBack() },
                    onNavigateToRimeFileBrowser = {},
                    startImport = true,
                )
            }
            composable(SettingsRoutes.ModelLocal) {
                ModelLocalContent(onBack = { goBack() })
            }
            composable(SettingsRoutes.Theme) {
                ThemeSettingsContent(
                    onBack = { goBack() },
                    onThemeChanged = onThemeChanged
                )
            }
            composable(SettingsRoutes.KeyEffect) {
                KeyEffectSettingsContent(onBack = { goBack() })
            }
            composable(
                "${SettingsRoutes.LayoutDisplay}?page={page}",
                arguments = listOf(navArgument("page") { type = NavType.StringType; nullable = true; defaultValue = null })
            ) { entry ->
                LayoutDisplaySettingsContent(
                    onBack = { goBack() },
                    onOpenLayout = { navController.navigate(it) },
                    initialPage = entry.arguments?.getString("page"),
                )
            }
            LayoutInputCategory.entries.forEach { category ->
                composable(category.route) {
                    LayoutInputSettingsContent(category, onBack = { goBack() },
                        onNavigate = { route ->
                            if (route != SettingsRoutes.GlideContribute && route.isNotBlank()) {
                                runCatching { navController.navigate(route) }
                            }
                        })
                }
            }
            composable(SettingsRoutes.SmartPrediction) {
                SmartPredictionSettingsContent(onBack = { goBack() })
            }
            composable(SettingsRoutes.SpeechToText) {
                SpeechToTextSettingsContent(
                    onBack = { goBack() },
                    onNavigateToSetupGuide = {},
                    onNavigateToPluginSettings = {},
                )
            }
            composable(SettingsRoutes.Dictionary) {
                DictionarySettingsContent(
                    onBack = { goBack() },
                    onCellDictionaries = { navController.navigate(SettingsRoutes.CellDictionaries) },
                    onContribute = {},
                )
            }
            composable(SettingsRoutes.CellDictionaries) {
                CellDictionarySettingsContent(onBack = { goBack() })
            }
            composable(SettingsRoutes.ClipboardSync) {
                ClipboardSyncSettingsContent(
                    onBack = { goBack() },
                    onNavigateToPlugins = {},
                    onOpenWebDav = { navController.navigate(SettingsRoutes.WebDav) },
                )
            }
            composable(SettingsRoutes.ClipboardPanel) {
                ClipboardPanelSettingsContent(
                    onBack = { goBack() },
                    onNavigateToGroups = {},
                    onNavigateToSync = { navController.navigate(SettingsRoutes.ClipboardSync) },
                )
            }
            composable(SettingsRoutes.KeyboardResize) {
                KeyboardPanelSettingsContent(com.kingzcheung.xime.keyboard.KeyboardPanelLaunch.Panel.RESIZE) { goBack() }
            }
            composable(SettingsRoutes.ToolbarArrange) {
                KeyboardPanelSettingsContent(com.kingzcheung.xime.keyboard.KeyboardPanelLaunch.Panel.ARRANGE) { goBack() }
            }
            composable(SettingsRoutes.Backup) {
                BackupSettingsContent(onBack = { goBack() },
                    onOpenWebDav = { navController.navigate(SettingsRoutes.WebDav) })
            }
            composable(SettingsRoutes.WebDav) {
                WebDavSettingsContent(onBack = { goBack() })
            }
            composable(SettingsRoutes.About) {
                AboutContent(
                    onBack = { goBack() },
                    onNavigateToPrivacy = { navController.navigate(SettingsRoutes.Privacy) },
                    onNavigateToLicenses = { navController.navigate(SettingsRoutes.Licenses) },
                    onNavigateToCredits = { navController.navigate(SettingsRoutes.Credits) },
                    onNavigateToReleaseNotes = {},
                    onNavigateToLogViewer = { navController.navigate(SettingsRoutes.LogViewer) },
                    onNavigateToFeedback = {},
                    onNavigateToStorageSpace = { navController.navigate(SettingsRoutes.StorageSpace) }
                )
            }
            composable(SettingsRoutes.StorageSpace) {
                StorageSpaceScreen(
                    onBack = { goBack() },
                    onNavigateToPlugins = {},
                    onNavigateToModels = { navController.navigate(SettingsRoutes.ModelLocal) },
                    onNavigateToPerformance = {}
                )
            }
            composable(SettingsRoutes.LogViewer) {
                LogViewerScreen(onBack = { goBack() })
            }
            composable(SettingsRoutes.Privacy) {
                PrivacyPolicyContent(onBack = { goBack() })
            }
            composable(SettingsRoutes.Licenses) {
                LicensesContent(onBack = { goBack() })
            }
            composable(SettingsRoutes.Credits) {
                CreditsContent(onBack = { goBack() })
            }
        }
    }
}
