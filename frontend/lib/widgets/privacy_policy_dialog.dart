import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

Future<void> showPrivacyPolicyDialog(BuildContext context) {
  final strings = AppStrings.of(context);
  final isRu = strings.isRussian;

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(strings.privacyPolicy),
      content: SingleChildScrollView(
        child: SelectableText(
          isRu
              ? 'RunCoach AI (разработчик: Arislanbek Allanazarov) хранит данные '
                  'аккаунта (email, имя, хеш пароля), параметры профиля бегуна, '
                  'ваши пробежки и планы тренировок.\n\n'
                  '• AI-коучинг: показатели пробежки и погода передаются в OpenRouter '
                  'для генерации рекомендаций. Email и пароль в OpenRouter не отправляются.\n'
                  '• Погода и GPS: координаты используются для погоды (Open-Meteo) '
                  'и расчёта дистанции при записи пробежки.\n'
                  '• Удаление данных: вы можете в любой момент полностью удалить '
                  'аккаунт и все данные в разделе «Профиль → Удалить аккаунт».\n\n'
                  'Полная политика:\n'
                  'https://arslanbekallanazarov1-beep.github.io/runcoach-ai/privacy.html\n'
                  'Удаление вне приложения:\n'
                  'https://arslanbekallanazarov1-beep.github.io/runcoach-ai/delete-account.html\n'
                  'Поддержка: arslanbekallanazarov1@gmail.com'
              : 'RunCoach AI (developed by Arislanbek Allanazarov) stores your '
                  'account details (email, name, password hash), runner profile '
                  'settings, runs, and training plans.\n\n'
                  '• AI coaching: workout metrics and weather data are sent to OpenRouter '
                  'to generate feedback. Your email and password are never sent to OpenRouter.\n'
                  '• Weather & GPS: location is used for local weather (Open-Meteo) '
                  'and distance tracking during GPS run recording.\n'
                  '• Account deletion: you can permanently delete your account and all '
                  'data anytime via Profile → Delete account.\n\n'
                  'Full Privacy Policy:\n'
                  'https://arslanbekallanazarov1-beep.github.io/runcoach-ai/privacy.html\n'
                  'Web Account Deletion:\n'
                  'https://arslanbekallanazarov1-beep.github.io/runcoach-ai/delete-account.html\n'
                  'Contact: arslanbekallanazarov1@gmail.com',
          style: Theme.of(dialogContext).textTheme.bodyMedium,
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(isRu ? 'Понятно' : 'Close'),
        ),
      ],
    ),
  );
}
