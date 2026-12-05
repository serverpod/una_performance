/// Off the web a run stays in one process: there is no page to reload.
bool get canReload => false;

String? readPendingRun() => null;

void writePendingRun(String? value) {}

void reloadPage() {}
