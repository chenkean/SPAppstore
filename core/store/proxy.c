/* proxy.c - GitHub proxy acceleration. On as shipped: <data>\proxy-off, when it is there, means off.
 *
 * Nothing is written on the first start, so a fresh unit is on without leaving a mark. Switching only writes or
 * removes that one small file, and never while a job is reading the network. The switch is applied to http.c,
 * which decides for every GitHub address (packages, icons, pages and indexes) whether to go through gh-proxy.com. */
#include "util/util.h"
#include "platform/platform.h"
#include "net/net.h"
#include "store/store.h"
#include "store/internal.h"

void proxy_load(void)
{
  char path[300];
  data_path(path, sizeof path, "proxy-off");
  g_st.proxy = !pl_exists(path);                     /* no file: on, the way it is shipped */
  http_proxy(g_st.proxy);
  pl_log("proxy: GitHub acceleration is %s", g_st.proxy ? "on" : "off");
}

const char *proxy_set(int on)
{
  char path[300];
  data_path(path, sizeof path, "proxy-off");
  if (on ? (pl_exists(path) && pl_delete(path)) : pl_write_all(path, "0", 1))
    return "The choice could not be saved.";
  pl_lock(); g_st.proxy = !!on; pl_unlock();
  http_proxy(!!on);
  pl_log("proxy: GitHub acceleration is %s", on ? "on" : "off");
  return 0;
}
