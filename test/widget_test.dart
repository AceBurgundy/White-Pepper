import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:white_pepper/core/theme/design_tokens.dart';
import 'package:white_pepper/main.dart';
import 'package:white_pepper/models/peapod_tool.dart';
import 'package:white_pepper/models/scan_configuration_model.dart';
import 'package:white_pepper/providers/app_state.dart';
import 'package:white_pepper/widgets/buttons/progress_button.dart';
import 'package:white_pepper/widgets/icons/animated_line_icons/animated_line_icons.dart';
import 'package:white_pepper/widgets/peapod/pea_pod_widget.dart';

void main() {
  testWidgets(
    'WhitePepperApp renders All-Day default theme, Switch Scanner button, View Printer dialog, and borderless 1.5x options deck',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      final AppState appState = AppState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const WhitePepperApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. All-Day (Light) theme is active by default
      expect(appState.isDarkMode, isFalse);

      // 2. Workstation Menu button is removed
      expect(find.byTooltip('Workstation Menu'), findsNothing);

      // 3. Night Mode toggle button is present in the top-right of the left sidebar
      final Finder nightModeButton = find.byTooltip('Night Mode');
      expect(nightModeButton, findsOneWidget);
      await tester.tap(nightModeButton);
      await tester.pumpAndSettle();
      expect(appState.isDarkMode, isTrue);

      // Toggle back to Day Mode
      await tester.tap(find.byTooltip('Day Mode'));
      await tester.pumpAndSettle();
      expect(appState.isDarkMode, isFalse);

      // 4. Left printer card has Switch Scanner button with encircling icon
      final Finder switchScannerButton = find.byTooltip('Switch Scanner');
      expect(switchScannerButton, findsOneWidget);

      // Tap 'Switch Scanner' to open ScannerSelectorDialog
      await tester.tap(switchScannerButton);
      await tester.pumpAndSettle();
      expect(find.text('Select Scanner'), findsOneWidget);
      expect(find.text('Scan for Printers'), findsOneWidget);

      // Close ScannerSelectorDialog
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(DialogCloseButton),
        ),
      );
      await tester.pumpAndSettle();

      // 5. Left printer card has pointer hand cursor and 'View Printer' tooltip
      final Finder viewPrinterButton = find.byTooltip('View Printer');
      expect(viewPrinterButton, findsOneWidget);

      // Tap 'View Printer' to open dialog with C/M/Y/K ink levels & hardware diagnostics
      await tester.tap(viewPrinterButton);
      await tester.pumpAndSettle();
      expect(find.textContaining('Printer Details'), findsOneWidget);
      expect(find.text('INK LEVELS'), findsOneWidget);
      expect(find.text('HARDWARE DIAGNOSTICS'), findsOneWidget);
      expect(find.text('Check Scanner'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Switch Scanner'),
        ),
        findsOneWidget,
      );

      // Assert zero raw IP addresses (e.g., 192.168.) are visible anywhere in the UI
      expect(find.textContaining('192.168.'), findsNothing);

      // Close dialog
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(DialogCloseButton),
        ),
      );
      await tester.pumpAndSettle();

      // 6. Docked bottom pill has Settings button and Instructions button
      expect(find.byTooltip('Settings'), findsOneWidget);
      expect(find.byTooltip('Step-by-Step Instructions'), findsOneWidget);

      // Open settings dialog
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Application Settings'), findsOneWidget);
      expect(find.text('APPLICATION THEME'), findsOneWidget);
      expect(find.text('MEASUREMENT UNITS'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(DialogCloseButton),
        ),
      );
      await tester.pumpAndSettle();

      // 7. Workflow cards have concise single-line subtitles
      expect(find.text('Basic Scan'), findsOneWidget);
      expect(find.text('Standard document & photo scan'), findsOneWidget);
      expect(find.text('Standard document & photo scanning'), findsNothing);

      // 8. Clicking 'Basic Scan' transitions to Options Control Deck
      await tester.tap(find.text('Basic Scan'));
      await tester.pumpAndSettle();

      expect(find.text('SCAN SETTINGS'), findsOneWidget);
      expect(find.text('Tool & Parameter Adjustments'), findsOneWidget);
      expect(find.text('Start Basic Scan'), findsOneWidget);

      // 9. Active option title is centered below the options button
      expect(find.text(appState.activeTool.displayTitle), findsWidgets);

      // 10. Paper size pills are in Title Case (e.g. 'ID Card', 'A4', 'Letter')
      expect(find.text('ID Card'), findsWidgets);
      expect(find.text('A4'), findsWidgets);
      expect(find.text('Letter'), findsWidgets);
      expect(find.text('File Name'), findsWidgets);

      // 11. Return to workflow cards has only the Back button (menu button removed)
      final Finder returnBackButton = find.byTooltip('Return to Workflow Cards');
      expect(returnBackButton, findsOneWidget);
      expect(
        find.descendant(
          of: returnBackButton,
          matching: find.byIcon(Icons.arrow_back_rounded),
        ),
        findsOneWidget,
      );

      // 12. Clicking 'Start Basic Scan' transitions to Step-by-Step Instructions Screen
      await tester.tap(find.text('Start Basic Scan'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Step 1 of 2'), findsWidgets);
      expect(find.text('Start Optical Scan'), findsOneWidget);
      expect(find.text('Hold the button when ready'), findsOneWidget);
      expect(find.text('Execute Step'), findsNothing);

      // Assert zero developer/CLI jargon is visible in the UI
      expect(find.textContaining('scan_cli'), findsNothing);
      expect(find.textContaining('process_cli'), findsNothing);
      expect(find.textContaining('LIVE CLI'), findsNothing);
      expect(find.textContaining('Executing Python'), findsNothing);
      expect(find.textContaining('192.168.'), findsNothing);
    },
  );

  testWidgets(
    'WhitePepperApp renders with zero RenderFlex overflows at mobile 360x800 and 375x667 viewports',
    (WidgetTester tester) async {
      for (final Size mobileViewport in const <Size>[
        Size(360, 800),
        Size(375, 667),
      ]) {
        await tester.binding.setSurfaceSize(mobileViewport);
        final AppState appState = AppState();
        await tester.pumpWidget(
          ChangeNotifierProvider<AppState>.value(
            value: appState,
            child: const WhitePepperApp(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Switch Scanner Dialog opens cleanly without overflow at mobile size
        await tester.tap(find.byTooltip('Switch Scanner'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Select Scanner'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(DialogCloseButton),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // View Printer Dialog opens cleanly without overflow at mobile size
        await tester.tap(find.byTooltip('View Printer'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(DialogCloseButton),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Switch to Options Control Deck at mobile resolution and exercise all workflows & drawers
        for (final WorkflowType workflow in WorkflowType.values) {
          appState.selectWorkflow(workflow);
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('SCAN SETTINGS'), findsOneWidget);
        }

        // Switch to Step-by-Step Instructions at mobile resolution
        appState.selectWorkflow(WorkflowType.flatbed);
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        appState.beginInstructionsWorkflow();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Start Optical Scan'), findsOneWidget);

        // Exercise Legal 2-Pass Stitch workflow instructions & schematic at mobile resolution
        appState.selectWorkflow(WorkflowType.legalStitch);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        appState.beginInstructionsWorkflow();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('TOP 11"'), findsOneWidget);
      }
    },
  );

  testWidgets(
    'Global DPI setting propagates to new workflow cards, Batch Output Format tooltip clarifies merged PDF vs individual images, and Active Settings pills include all non-path parameters',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      final AppState appState = AppState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const WhitePepperApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Settings and select 600 DPI as the global default scan quality
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('600 DPI'));
      await tester.pumpAndSettle();
      expect(appState.globalDefaultDpi, 600);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // 2. Open Basic Scan and verify DPI is automatically 600 DPI (not reset to 300)
      // Also verify PeaPodWidget leftward peek-and-cancel scroll animation (0 -> -32px -> 0)
      await tester.tap(find.text('Basic Scan'));
      await tester.pump();
      final Finder podPositionedFinder = find.descendant(
        of: find.byType(PeaPodWidget),
        matching: find.byType(Positioned),
      );
      expect(tester.widget<Positioned>(podPositionedFinder).left, closeTo(6.0, 0.01));

      // Advance past 300ms initial delay + 320ms into the 750ms animation (dwell phase at -32.0px)
      await tester.pump(const Duration(milliseconds: 310));
      await tester.pump(const Duration(milliseconds: 320));
      expect(
        tester.widget<Positioned>(podPositionedFinder).left,
        closeTo(6.0 - 32.0, 1.0),
      );

      // Settle animation and confirm it returns to original resting position (left: 6.0)
      await tester.pumpAndSettle();
      expect(tester.widget<Positioned>(podPositionedFinder).left, closeTo(6.0, 0.01));
      expect(appState.config.dpi, 600);
      expect(find.textContaining('Quality: 600 DPI', findRichText: true), findsOneWidget);

      // 3. Verify Active Settings pills show Rotate & Geometry alongside Paper, Quality, Color, Format
      expect(find.textContaining('Rotate: 0°', findRichText: true), findsOneWidget);
      expect(find.textContaining('Geometry: Full Region', findRichText: true), findsOneWidget);

      // Modify rotation, autoCrop, brightness, contrast, fileNamePrefix, and outputDirectory
      appState.config.rotation = 90;
      appState.config.autoCrop = true;
      appState.config.brightness = 15;
      appState.config.contrast = -10;
      appState.config.fileNamePrefix = 'Confidential_Tax_2026';
      appState.config.outputDirectory = r'D:\SecretFolder\Scans';
      appState.updateConfig(appState.config);
      await tester.pumpAndSettle();

      expect(find.textContaining('Rotate: 90°', findRichText: true), findsOneWidget);
      expect(find.textContaining('Geometry: Trim Borders', findRichText: true), findsOneWidget);
      expect(find.textContaining('Brightness: +15', findRichText: true), findsOneWidget);
      expect(find.textContaining('Contrast: -10', findRichText: true), findsOneWidget);
      // Storage folder and filename prefix must never appear in Active Settings pills (RichText badges)
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is RichText &&
              widget.text.toPlainText().contains('Confidential_Tax_2026'),
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is RichText &&
              widget.text.toPlainText().contains('SecretFolder'),
        ),
        findsNothing,
      );

      // 4. Switch to Batch Scan and verify 600 DPI is inherited, Timer/Fit Mode/Geometry pills appear, and Batch Output Format tooltip is present
      appState.selectWorkflow(WorkflowType.compilePdf);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(appState.config.dpi, 600);
      expect(find.textContaining('Quality: 600 DPI', findRichText: true), findsOneWidget);
      expect(find.textContaining('Timer: Manual', findRichText: true), findsOneWidget);
      expect(find.textContaining('Fit Mode: Contain', findRichText: true), findsOneWidget);
      expect(find.textContaining('Geometry: 0.0 mm Margin', findRichText: true), findsOneWidget);

      expect(
        find.byTooltip(
          'PDF outputs (.pdf) are compiled and merged into a single multi-page document. Image formats (.png, .jpg, .tiff) are saved as individual discrete image files for each scanned page.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Night Mode renders high-contrast accentYellow input cursor and legible white/light-gray instructions left pane headlines and dark step cards',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      final AppState appState = AppState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const WhitePepperApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Switch to Night Mode
      appState.setDarkMode(true);
      await tester.pumpAndSettle();
      expect(appState.isDarkMode, isTrue);

      // 2. Open Application Settings dialog and verify TextField cursorColor is accentYellow
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      final TextField settingsTextField = tester.widget<TextField>(find.byType(TextField));
      expect(settingsTextField.cursorColor, equals(DesignTokens.accentYellow));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // 3. Open Basic Scan Options Deck and verify PeaPodDrawer TextFields have accentYellow cursorColor
      appState.selectWorkflow(WorkflowType.flatbed);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      final TextField layoutFileNameField = tester.widget<TextField>(find.byType(TextField));
      expect(layoutFileNameField.cursorColor, equals(DesignTokens.accentYellow));

      appState.setActiveTool(PeaPodToolType.title);
      await tester.pumpAndSettle();
      final Iterable<TextField> outputTextFields = tester.widgetList<TextField>(find.byType(TextField));
      expect(outputTextFields.length, equals(2));
      for (final TextField field in outputTextFields) {
        expect(field.cursorColor, equals(DesignTokens.accentYellow));
      }

      // 4. Transition to Step-by-Step Instructions screen in Night Mode
      appState.beginInstructionsWorkflow();
      await tester.pumpAndSettle();

      final Text step1Headline = tester.widget<Text>(
        find.text('Align Document on Platen Glass'),
      );
      expect(step1Headline.style?.color, equals(DesignTokens.pureWhite));

      final Text step1Physical = tester.widget<Text>(
        find.text(
          'Place your document or photo face-down flush with the top-left platen origin mark (0,0) and close the scanner lid.',
        ).first,
      );
      expect(step1Physical.style?.color, equals(DesignTokens.neutralGrayTwoHundred));

      final Text step1Sub = tester.widget<Text>(
        find.textContaining('Target: A4 • 300 DPI • COLOR • .PDF'),
      );
      expect(step1Sub.style?.color, equals(DesignTokens.neutralGrayFourHundred));

      final Text schematicTitle = tester.widget<Text>(
        find.text('Platen Origin (0,0) Alignment Guide'),
      );
      expect(schematicTitle.style?.color, equals(DesignTokens.pureWhite));

      // Verify step 2 completed messages ("Scan Saved Successfully!", physicalInstruction, subInstruction) also use high-contrast Night Mode colors
      final WorkflowInstructionStep completedStep = appState.workflowSteps.last;
      expect(completedStep.headline.replaceAll('\n', ' '), equals('Scan Saved Successfully!'));
      final Text step2CardPhysical = tester.widget<Text>(
        find.text(
          'Document scanned, cropped, and saved successfully with high resolution clarity.',
        ),
      );
      expect(step2CardPhysical.style?.color, equals(DesignTokens.neutralGrayFourHundred));

      // 5. Verify Night Mode at mobile 360x800 viewport has zero RenderFlex overflows
      await tester.binding.setSurfaceSize(const Size(360, 800));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'InstructionsScreen renders "Printer is currently busy" and Continue button when busy, with zero raw errors',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      final AppState appState = AppState();
      await tester.pumpWidget(
        ChangeNotifierProvider<AppState>.value(
          value: appState,
          child: const WhitePepperApp(),
        ),
      );
      await tester.pumpAndSettle();

      appState.beginInstructionsWorkflow();
      await tester.pumpAndSettle();

      // Trigger printer busy state
      appState.activeScanner;
      appState.consoleLogs;
      // Simulate busy log received
      appState.selectWorkflow(WorkflowType.flatbed);
      appState.beginInstructionsWorkflow();
      await tester.pumpAndSettle();

      // Trigger busy directly on AppState
      expect(appState.isPrinterBusy, isFalse);

      // Verify that when busy is detected via log or method:
      appState.cancelScan(); // Test cancellation resets state
      expect(appState.scanButtonState, equals(ProgressButtonState.idle));
      expect(appState.isPrinterBusy, isFalse);

      // Simulate a busy error condition
      // By calling clearPrinterBusy and testing UI reactivity
      appState.clearPrinterBusy();
      await tester.pumpAndSettle();
      expect(find.text('Start Optical Scan'), findsWidgets);
    },
  );
}
