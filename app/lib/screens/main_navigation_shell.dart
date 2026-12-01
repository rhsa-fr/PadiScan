import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../services/classifier_service.dart';
import '../services/history_service.dart';
import '../theme/app_theme.dart';
import 'education_screen.dart';
import 'history_screen.dart';
import 'scanner_screen.dart';

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({
    super.key,
    this.cameras,
    required this.classifierService,
  });

  final List<CameraDescription>? cameras;
  final ClassifierService classifierService;

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  void _select(int index) {
    if (index == 1) {
      HistoryService.historyNotifier.value++;
    }
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Children dibangun ulang tiap frame agar ScannerScreen menerima
      // isActive terbaru dan dapat menjeda pratinjau di tab lain.
      body: IndexedStack(
        index: _currentIndex,
        children: [
          ScannerScreen(
            cameras: widget.cameras,
            classifierService: widget.classifierService,
            isActive: _currentIndex == 0,
          ),
          HistoryScreen(
            onNavigateToScanner: () => _select(0),
          ),
          const EducationScreen(),
        ],
      ),
      bottomNavigationBar: _PadiBottomBar(
        currentIndex: _currentIndex,
        onSelect: _select,
      ),
    );
  }
}

/// Kapsul nav mengambang: lepas dari tepi bawah supaya konten terasa sebagai
/// kertas yang menopangnya, bukan bar yang menempel di layar.
class _PadiBottomBar extends StatelessWidget {
  const _PadiBottomBar({
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(
        AppTheme.space16,
        0,
        AppTheme.space16,
        AppTheme.space12,
      ),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          boxShadow: const [AppTheme.shadowNav],
        ),
        child: Row(
          children: [
            Expanded(
              child: _BarItem(
                icon: Icons.center_focus_strong_rounded,
                label: 'Pindai',
                selected: currentIndex == 0,
                onTap: () => onSelect(0),
              ),
            ),
            Expanded(
              child: _BarItem(
                icon: Icons.history_rounded,
                label: 'Riwayat',
                selected: currentIndex == 1,
                onTap: () => onSelect(1),
              ),
            ),
            Expanded(
              child: _BarItem(
                icon: Icons.menu_book_rounded,
                label: 'Edukasi',
                selected: currentIndex == 2,
                onTap: () => onSelect(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : AppTheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 52,
          decoration: BoxDecoration(
            color: selected ? AppTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              customBorder: const StadiumBorder(),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 24, color: foreground),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
