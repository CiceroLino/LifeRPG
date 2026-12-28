import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/player.dart';
import '../../../core/utils/energy_schedule_calculator.dart';
import '../../../core/utils/xp_calculator.dart';
import '../common/avatar_image.dart';
import '../../../l10n/app_localizations.dart';

class PlayerStatsHeader extends StatelessWidget {
  final Player player;
  final int maxHp;
  final ValueChanged<int>? onTabChanged;
  final ValueChanged<int>? onManualEnergyChanged;
  final VoidCallback? onProfileTap;
  final bool showTabs;
  final int initialTabIndex;
  final bool showXpBar;

  const PlayerStatsHeader({
    super.key,
    required this.player,
    this.maxHp = 100,
    this.onTabChanged,
    this.onManualEnergyChanged,
    this.onProfileTap,
    this.showTabs = false,
    this.initialTabIndex = 0,
    this.showXpBar = true,
  });

  /// Calcula o XP atual no nível
  int get currentXp =>
      XPCalculator.xpInCurrentLevel(player.totalXP, player.level);

  /// Calcula o XP necessário para o próximo nível
  int get nextLevelXp => XPCalculator.xpForNextLevel(player.level);

  /// Calcula o progresso do XP (0.0 a 1.0)
  double get xpProgress {
    if (nextLevelXp == 0) return 0.0;
    return (currentXp / nextLevelXp).clamp(0.0, 1.0);
  }

  /// Formata números grandes com vírgulas
  String _formatNumber(int number) {
    return NumberFormat('#,###').format(number);
  }

  /// Formata o timer restante (placeholder - pode ser implementado com lógica real)
  String _formatTimeLeft(AppLocalizations l10n) {
    if (player.energyMode != 'auto') {
      return l10n.translate('manual');
    }
    if (player.wakeUpTime == null || player.sleepTime == null) {
      return l10n.translate('set_schedule');
    }

    final wake = _parseTodayTime(player.wakeUpTime!);
    final sleep = _parseTodayTime(player.sleepTime!);
    if (wake == null || sleep == null) {
      return '--:-- left';
    }

    final now = DateTime.now();
    final sleepAdjusted = sleep.isBefore(wake)
        ? sleep.add(const Duration(days: 1))
        : sleep;
    final nowAdjusted = now.isBefore(wake)
        ? now.add(const Duration(days: 1))
        : now;

    final target = nowAdjusted.isBefore(sleepAdjusted)
        ? sleepAdjusted
        : wake.add(const Duration(days: 1));
    final remaining = target.difference(nowAdjusted);
    if (remaining.isNegative) {
      return l10n.translate('zero_energy_time_left');
    }
    final h = remaining.inHours.toString().padLeft(2, '0');
    final m = (remaining.inMinutes % 60).toString().padLeft(2, '0');
    return '$h:$m left';
  }

  DateTime? _parseTodayTime(String time) {
    final parts = time.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final autoEnergy = EnergyScheduleCalculator.compute(
      now: DateTime.now(),
      wakeUpTime: player.wakeUpTime,
      sleepTime: player.sleepTime,
    );
    final isAutoMode =
        player.energyMode == 'auto' && autoEnergy.isAutoConfigured;
    final energyPercent = isAutoMode
        ? autoEnergy.energyPercent
        : player.currentEnergy.toDouble();
    final energyProgress = (energyPercent / maxHp).clamp(0.0, 1.0);
    final energyValue = energyPercent.round().clamp(0, maxHp);
    final hpFillColor = isAutoMode
        ? (autoEnergy.isCharging
              ? Color.lerp(
                      AppTheme.accentRed,
                      Colors.cyanAccent,
                      (energyPercent / 100).clamp(0.0, 1.0),
                    ) ??
                    Colors.cyanAccent
              : AppTheme.accentRed)
        : AppTheme.accentRed;

    final content = Container(
      color: AppTheme.background,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // SEÇÃO SUPERIOR: Info do Jogador
          InkWell(
            onTap: onProfileTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  // Avatar (Esquerda)
                  _buildAvatar(),
                  const SizedBox(width: 12),

                  // Nome e Título (Centro)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          player.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          player.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Pontos e Nível (Direita)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Linha Superior: Diamante + Pontos
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.gem,
                            size: 14,
                            color: AppTheme.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${player.rewardPoints}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Linha Inferior: Nível GIGANTE e AMARELO
                      Text(
                        '${player.level}',
                        style: const TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFFD700), // Gold/Amber
                          height: 1.0,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // SEÇÃO DO MEIO: Barras de Progresso Stacked
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Barra de XP (Cima)
                if (showXpBar)
                  _buildProgressBar(
                    key: const Key('xp-bar'),
                    progress: xpProgress,
                    backgroundColor: const Color(0xFF424242),
                    fillColor: const Color(0xFF2196F3), // Azul Neon
                    height: 20,
                    label:
                        '${_formatNumber(currentXp)} / ${_formatNumber(nextLevelXp)}',
                    labelAlignment: Alignment.centerLeft,
                    labelPadding: const EdgeInsets.only(left: 8),
                  ),

                // Barra de HP (Baixo) - sem espaçamento
                _buildProgressBar(
                  key: const Key('energy-bar'),
                  progress: energyProgress,
                  backgroundColor: const Color(0xFF424242),
                  fillColor: hpFillColor,
                  height: 20,
                  label: '$energyValue/$maxHp',
                  labelAlignment: Alignment.centerLeft,
                  labelPadding: const EdgeInsets.only(left: 8),
                  rightLabel: _formatTimeLeft(l10n),
                  rightLabelPadding: const EdgeInsets.only(right: 8),
                  onTapDown: player.energyMode == 'manual'
                      ? (localX, width) {
                          if (onManualEnergyChanged == null || width <= 0) {
                            return;
                          }
                          final ratio = (localX / width).clamp(0.0, 1.0);
                          onManualEnergyChanged!(
                            (ratio * maxHp).round().clamp(0, maxHp),
                          );
                        }
                      : null,
                ),
              ],
            ),
          ),

          // SEÇÃO INFERIOR: Tabs/Filtros (apenas se showTabs == true)
          if (showTabs)
            Container(
              color: AppTheme.surface,
              child: TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                onTap: (index) => onTabChanged?.call(index),
                indicatorColor: AppTheme.primary,
                indicatorWeight: 3,
                labelColor: AppTheme.textPrimary,
                unselectedLabelColor: AppTheme.textSecondary,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0,
                ),
                tabs: [
                  Tab(text: l10n.translate('plan')),
                  Tab(text: l10n.translate('all')),
                  Tab(text: l10n.translate('next')),
                  Tab(text: l10n.translate('overdue')),
                  Tab(text: l10n.translate('today')),
                  Tab(text: l10n.translate('tomorrow')),
                ],
              ),
            ),
        ],
      ),
    );

    // Se showTabs é true, precisa do DefaultTabController
    if (showTabs) {
      return DefaultTabController(
        length: 6,
        initialIndex: initialTabIndex,
        child: content,
      );
    }

    return content;
  }

  /// Constrói o avatar
  Widget _buildAvatar() {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border, width: 1),
      ),
      child: player.avatarPath != null && player.avatarPath!.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _buildAvatarImage(player.avatarPath!),
            )
          : _buildAvatarPlaceholder(),
    );
  }

  /// Constrói a imagem do avatar suportando assets e arquivos customizados
  Widget _buildAvatarImage(String avatarPath) {
    return buildAvatarImage(
      avatarPath,
      placeholderBuilder: _buildAvatarPlaceholder,
      fit: BoxFit.cover,
    );
  }

  /// Placeholder do avatar
  Widget _buildAvatarPlaceholder() {
    return Center(
      child: Text(
        player.name.isNotEmpty
            ? player.name.characters.first.toUpperCase()
            : 'P',
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }

  /// Constrói uma barra de progresso customizada com texto sobreposto
  Widget _buildProgressBar({
    Key? key,
    required double progress,
    required Color backgroundColor,
    required Color fillColor,
    required double height,
    required String label,
    required Alignment labelAlignment,
    required EdgeInsets labelPadding,
    String? rightLabel,
    EdgeInsets? rightLabelPadding,
    void Function(double localX, double width)? onTapDown,
  }) {
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        key: key,
        height: height,
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              height: height,
              color: backgroundColor,
            ),
            FractionallySizedBox(
              widthFactor: progress.clamp(0.0, 1.0),
              child: Container(height: height, color: fillColor),
            ),
            Positioned.fill(
              child: Align(
                alignment: labelAlignment,
                child: Padding(
                  padding: labelPadding,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      shadows: [
                        Shadow(
                          offset: const Offset(0, 0),
                          blurRadius: 2,
                          color: Colors.black.withValues(alpha: 0.8),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (rightLabel != null)
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: rightLabelPadding ?? EdgeInsets.zero,
                    child: Text(
                      rightLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            offset: const Offset(0, 0),
                            blurRadius: 2,
                            color: Colors.black.withValues(alpha: 0.8),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (onTapDown == null) return bar;
    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) =>
              onTapDown(details.localPosition.dx, constraints.maxWidth),
          onHorizontalDragUpdate: (details) =>
              onTapDown(details.localPosition.dx, constraints.maxWidth),
          child: bar,
        );
      },
    );
  }
}
