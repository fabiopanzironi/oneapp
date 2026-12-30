part of 'sync_lan_screen.dart';

mixin _BackupLayout on _DatabaseScreenStateBase {
  @override
  Widget _buildEsitoIcona() {
    if (!_importedOk) {
      return const Icon(
        Icons.info_outline,
        color: kAppPrimary,
        size: 28,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.asset(
        'assets/logo.png',
        width: 32,
        height: 32,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/logo',
          width: 32,
          height: 32,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.check_circle,
            color: Color(0xFF2E7D32),
            size: 28,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _importing || _backingUp;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!busy && !didPop && Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: OneAppTopHeader(showSettings: false,
          onOpenDatabase: () {
            if (!busy && Navigator.of(context).canPop()) {
              Navigator.of(context).pop(true);
            }
          },
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Backup e Restore',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Attività: $_numeroAttivita • Categorie: $_numeroCategorie',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: kAppPrimary,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: busy ? null : _eseguiBackup,
                icon: _backingUp
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.backup_outlined),
                label: Text(_backingUp ? 'Backup in corso...' : 'Backup'),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: busy ? null : _avviaRestore,
                icon: _importing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.file_download_done),
                label: Text(_importing ? 'Restore in corso...' : 'Restore'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.redAccent),
                ),
                onPressed: busy ? null : _apriDialogResetTotale,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Reset totale database'),
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _importedOk
                        ? const Color(0xFFE8F5E9)
                        : const Color(0xFFE3F2FD),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _importedOk
                          ? const Color(0xFF2E7D32)
                          : kAppPrimary,
                    ),
                  ),
                  child: Row(
                    children: [
                      _buildEsitoIcona(),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _importedOk ? const Color(0xFF1B5E20) : kAppPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
