from pathlib import Path
import os,sys,subprocess,time,json
from urllib.parse import unquote,urlsplit
from gi.repository import Gio,GLib
name='org.freedesktop.impl.portal.desktop.faro'
iface='org.freedesktop.impl.portal.FileChooser'
path='/org/freedesktop/portal/desktop'
work=Path(os.environ['FARO_TEST_DIR'])
file=work/'qa 100% # %20.txt'
file.write_text('QA')
options={'current_folder':GLib.Variant('ay',os.fsencode(work)+b'\0'),'filters':GLib.Variant('a(sa(us))',[('Texto',[(0,'*.txt')])])}
bus=Gio.bus_get_sync(Gio.BusType.SESSION,None)
if len(sys.argv)>1:
  if sys.argv[1]=='SaveFile':
    options['current_name']=GLib.Variant('s','guardar 100% #.txt')
  if sys.argv[1]=='SaveFiles':
    names=['qa 100% # %20.txt','qa 100% # %20.txt','normal.txt'] if sys.argv[2]!='traversal' else ['../escape.txt']
    options['files']=GLib.Variant('aay',[os.fsencode(n)+b'\0' for n in names])
  result=bus.call_sync(name,path,iface,sys.argv[1],GLib.Variant('(osssa{sv})',('/org/freedesktop/portal/desktop/request/test/'+sys.argv[2],'test','','QA '+sys.argv[2],options)),None,Gio.DBusCallFlags.NONE,20000,None)
  print(json.dumps(result.unpack()))
  sys.exit()
p=subprocess.Popen(['/usr/bin/python3',str(Path(__file__).resolve().parents[1] / 'portal/faro_chooser.py')])
def x(*args):
  return subprocess.run(['xdotool',*args],capture_output=True,text=True,check=True).stdout.strip()
def launch(method,handle):
  q=subprocess.Popen([sys.executable,__file__,method,handle],stdout=subprocess.PIPE,text=True)
  for _ in range(50):
    try:
      wid=x('search','--onlyvisible','--name','QA '+handle).splitlines()[0]
      x('windowfocus','--sync',wid)
      time.sleep(.25)
      return q,wid
    except (subprocess.CalledProcessError,IndexError): time.sleep(.1)
  raise RuntimeError('window missing '+handle)
try:
  for _ in range(50):
    if bus.call_sync('org.freedesktop.DBus','/org/freedesktop/DBus','org.freedesktop.DBus','NameHasOwner',GLib.Variant('(s)',(name,)),None,Gio.DBusCallFlags.NONE,2000,None).unpack()[0]: break
    time.sleep(.1)
  q,wid=launch('OpenFile','open')
  x('key','ctrl+l')
  time.sleep(.15)
  x('type','--',str(file))
  x('key','Return')
  result=json.loads(q.communicate(timeout=12)[0])
  print('OPEN',result,flush=True)
  assert result[0]==0 and result[1]['uris']==[file.as_uri()],result
  q,wid=launch('OpenFile','cancel')
  x('key','Escape')
  result=json.loads(q.communicate(timeout=12)[0])
  print('CANCEL',result,flush=True)
  assert result==[1,{}],result
  q,wid=launch('OpenFile','close')
  bus.call_sync(name,'/org/freedesktop/portal/desktop/request/test/close','org.freedesktop.impl.portal.Request','Close',None,None,Gio.DBusCallFlags.NONE,5000,None)
  result=json.loads(q.communicate(timeout=12)[0])
  print('CLOSE',result,flush=True)
  assert result==[1,{}],result
  q,wid=launch('SaveFile','save')
  x('key','Return')
  result=json.loads(q.communicate(timeout=12)[0])
  print('SAVE',result,flush=True)
  assert result[0]==0 and result[1]['uris']==[(work/'guardar 100% #.txt').as_uri()],result
  assert not (work/'guardar 100% #.txt').exists()
  q,wid=launch('SaveFiles','files')
  x('key','Return')
  result=json.loads(q.communicate(timeout=12)[0])
  print('FILES',result,flush=True)
  assert result[0]==0 and [Path(unquote(urlsplit(uri).path)) for uri in result[1]['uris']]==[work/'qa 100% # %20 (1).txt',work/'qa 100% # %20 (2).txt',work/'normal.txt'],result
  result=json.loads(subprocess.check_output([sys.executable,__file__,'SaveFiles','traversal'],text=True,timeout=8))
  print('TRAVERSAL',result,flush=True)
  assert result[0]!=0 and not result[1],result
finally:
  p.terminate()
  p.wait(timeout=5)
