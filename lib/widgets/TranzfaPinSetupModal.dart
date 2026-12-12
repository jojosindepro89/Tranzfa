import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../services/SecurityService.dart';
import 'TranzfaUi.dart';

/// Shared bottom sheet for creating a new 4-digit PIN (right after sign-in)
/// or updating an existing PIN from Profile. Returns `true` when saved.
Future<bool> showTranzfaPinSetupModal(
  BuildContext context, {
  bool isInitialSetup = false,
}) async {
  final t = TranzfaTokens.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      String confirmPin = '';
      bool isSaving = false;
      String? localError;
      return TranzfaTextControllerScope(
        builder: (_, pinController) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 20,
            left: 20,
            right: 20,
          ),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: t.textAccent, width: 2)),
          ),
          child: StatefulBuilder(
            builder: (modalCtx, setModalState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isInitialSetup
                        ? 'Create Your User PIN'
                        : 'Change Transaction PIN',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isInitialSetup
                        ? 'Set a 4-digit PIN to sign in quickly and authorize transfers & cards.'
                        : 'Set a new 4-digit PIN for transfers, cards, and bills.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    key: const Key('pinSetupPrimaryField'),
                    controller: pinController,
                    autofocus: true,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: const InputDecoration(
                      labelText: '4 Digit PIN',
                      hintText: 'Avoid 1234 or repeated digits',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('pinSetupConfirmField'),
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (v) => confirmPin = v.trim(),
                    style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Confirm 4 Digit PIN',
                      hintText: 'Re-enter 4-digit PIN',
                    ),
                  ),
                  if (localError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      localError!,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.crimson,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TranzfaPrimaryButton(
                    key: const Key('pinSetupSaveBtn'),
                    label: isInitialSetup ? 'Create 4-Digit PIN' : 'Update PIN',
                    isLoading: isSaving,
                    onPressed: () async {
                      final pin = pinController.text.trim();
                      final confirm = confirmPin.isEmpty ? pin : confirmPin;
                      if (pin.length != 4 || SecurityService.isWeakPin(pin)) {
                        setModalState(
                          () => localError =
                              'Choose a stronger 4-digit PIN (avoid repeated or sequential digits like 1234).',
                        );
                        return;
                      }
                      if (pin != confirm) {
                        setModalState(
                          () => localError = 'PIN entries do not match.',
                        );
                        return;
                      }

                      final bankService = Provider.of<BankingService>(
                        context,
                        listen: false,
                      );
                      if (ApiService.hasLiveSession) {
                        setModalState(() {
                          isSaving = true;
                          localError = null;
                        });
                        final res = await ApiService.setTransactionPin(
                          pin: pin,
                          confirmPin: confirm,
                        );
                        if (!ctx.mounted) return;
                        if (res['success'] != true) {
                          setModalState(() {
                            isSaving = false;
                            localError = res['message']?.toString() ??
                                'Failed to save PIN.';
                          });
                          return;
                        }
                        bankService.markServerPinSet(true);
                      }

                      final err = bankService.updateTransactionPin(pin);
                      if (!ctx.mounted) return;
                      if (err == null) {
                        Navigator.pop(ctx, true);
                        messenger?.showSnackBar(
                          SnackBar(
                            content: Text(
                              isInitialSetup
                                  ? 'Your 4-digit Tranzfa PIN is ready!'
                                  : 'Transaction PIN updated successfully!',
                            ),
                          ),
                        );
                      } else {
                        setModalState(() {
                          isSaving = false;
                          localError = err;
                        });
                      }
                    },
                  ),
                  if (isInitialSetup) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      key: const Key('pinSetupLaterBtn'),
                      onPressed: isSaving ? null : () => Navigator.pop(ctx, false),
                      child: Text(
                        'Not now',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      );
    },
  );
  return result == true;
}
