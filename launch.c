#include <Python.h>
#include <mach-o/dyld.h>
#include <limits.h>
#include <libgen.h>
#include <stdio.h>
int main(void) {
    char exe[PATH_MAX], copy[PATH_MAX], script[PATH_MAX];
    uint32_t n = sizeof exe;
    if (_NSGetExecutablePath(exe, &n)) return 1;
    snprintf(copy,sizeof copy,"%s",exe);
    if (snprintf(script,sizeof script,"%s/../worker.py",dirname(copy)) >= sizeof script) return 1;
    char *args[] = {exe, "-ISB", script, NULL};
    return Py_BytesMain(3,args);
}
