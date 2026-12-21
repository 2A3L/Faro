#include <gio/gio.h>
#include <stdio.h>
#include <stdlib.h>
#include <dlfcn.h>
static GObject *vol, *mnt; static int mounted;
static void init(void) { if (!vol) { vol=g_object_new(G_TYPE_OBJECT,NULL); mnt=g_object_new(G_TYPE_OBJECT,NULL); mounted = getenv("FARO_MOCK_MOUNTED") != NULL; } }
GList *g_volume_monitor_get_volumes(GVolumeMonitor *m) { (void)m; init(); return g_list_append(NULL,g_object_ref(vol)); }
GMount *g_volume_get_mount(GVolume *v) { if ((void*)v==vol) return mounted?(GMount*)g_object_ref(mnt):NULL; return ((GMount *(*)(GVolume*))dlsym(RTLD_NEXT,"g_volume_get_mount"))(v); }
gboolean g_volume_can_mount(GVolume *v) { if ((void*)v==vol) return TRUE; return ((gboolean (*)(GVolume*))dlsym(RTLD_NEXT,"g_volume_can_mount"))(v); }
char *g_volume_get_name(GVolume *v) { if ((void*)v==vol) return g_strdup("Disco de prueba"); return ((char *(*)(GVolume*))dlsym(RTLD_NEXT,"g_volume_get_name"))(v); }
GFile *g_mount_get_root(GMount *v) { if ((void*)v==mnt) return g_file_new_for_path(getenv("FARO_MOCK_ROOT")); return ((GFile *(*)(GMount*))dlsym(RTLD_NEXT,"g_mount_get_root"))(v); }
void g_volume_mount(GVolume *v,GMountMountFlags f,GMountOperation *o,GCancellable *c,GAsyncReadyCallback cb,gpointer d) { (void)f;(void)c; FILE *s=fopen(getenv("FARO_MOCK_LOG"),"a");if(s){fputs(o ? "mount-auth\n" : "mount-without-auth\n",s);fclose(s);} GTask *t=g_task_new(v,NULL,cb,d); if (!o) g_task_return_new_error(t,G_IO_ERROR,G_IO_ERROR_PERMISSION_DENIED,"Falta operación de autenticación"); else if(getenv("FARO_MOCK_PASSWORD")) { g_signal_emit_by_name(o,"ask-password","Desbloquear",NULL,NULL,G_ASK_PASSWORD_NEED_PASSWORD); g_task_return_new_error(t,G_IO_ERROR,G_IO_ERROR_CANCELLED,"Cancelado"); } else if(getenv("FARO_MOCK_FAIL"))g_task_return_new_error(t,G_IO_ERROR,G_IO_ERROR_FAILED,"Fallo de prueba"); else {mounted=1;g_task_return_boolean(t,TRUE);}g_object_unref(t); }
gboolean g_volume_mount_finish(GVolume *v,GAsyncResult *r,GError **e){(void)v;return g_task_propagate_boolean(G_TASK(r),e);}

GList *g_volume_monitor_get_mounts(GVolumeMonitor *m) { (void)m; init(); return mounted ? g_list_append(NULL, g_object_ref(mnt)) : NULL; }
gboolean g_mount_is_shadowed(GMount *m) { if ((void*)m == mnt) return FALSE; return ((gboolean (*)(GMount*))dlsym(RTLD_NEXT,"g_mount_is_shadowed"))(m); }
char *g_mount_get_name(GMount *m) { if ((void*)m == mnt) return g_strdup("Disco de prueba"); return ((char *(*)(GMount*))dlsym(RTLD_NEXT,"g_mount_get_name"))(m); }

void g_mount_operation_reply(GMountOperation *o, GMountOperationResult result) { FILE *s=fopen(getenv("FARO_MOCK_LOG"),"a"); if(s){fprintf(s,"reply-%d\n",result);fclose(s);} ((void (*)(GMountOperation*,GMountOperationResult))dlsym(RTLD_NEXT,"g_mount_operation_reply"))(o,result); }
