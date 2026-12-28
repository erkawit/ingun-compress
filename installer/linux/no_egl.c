// A libEGL that has no graphics. Flutter asks for EGL as it starts and ends if
// the library is not there, even when it draws without it. The AppImage has this
// one beside its own GTK, as the graphics drivers of the system would not fit.
#include <stddef.h>
#include <string.h>

void* eglGetPlatformDisplayEXT(unsigned p, void* d, const int* a) { return NULL; }
void* eglGetDisplay(void* d) { return NULL; }
void* eglGetCurrentDisplay(void) { return NULL; }
void* eglGetCurrentContext(void) { return NULL; }
unsigned eglInitialize(void* d, int* major, int* minor) { return 0; }
unsigned eglTerminate(void* d) { return 0; }
unsigned eglChooseConfig(void* d, const int* a, void** c, int n, int* found) {
  *found = 0;
  return 0;
}
void* eglCreateContext(void* d, void* c, void* shared, const int* a) { return NULL; }
unsigned eglDestroyContext(void* d, void* c) { return 0; }
unsigned eglMakeCurrent(void* d, void* draw, void* read, void* c) { return 0; }
int eglGetError(void) { return 0x3001; }  // EGL_NOT_INITIALIZED

// Says only that the first function is there.
const char* eglQueryString(void* d, int name) {
  return name == 0x3055 ? "EGL_EXT_platform_base" : NULL;  // EGL_EXTENSIONS
}
void* eglGetProcAddress(const char* name) {
  return strcmp(name, "eglGetPlatformDisplayEXT") ? NULL : (void*)eglGetPlatformDisplayEXT;
}
