#!/usr/bin/env python3
"""A stand-in for the system's login service, on a bus of its own: it says what is possible and writes down what was asked for.
usage: lock_service.py <bus address> <log file>"""
import sys
from gi.repository import Gio, GLib
LOG = sys.argv[2]
M = "".join(f'<method name="{n}"><arg type="s" direction="out"/></method>' for n in ("CanSuspend", "CanHibernate", "CanHybridSleep", "CanSuspendThenHibernate", "CanReboot", "CanPowerOff", "CanRebootToFirmwareSetup"))
XML = f'''<node><interface name="org.freedesktop.login1.Manager">{M}
<method name="Suspend"><arg type="b" direction="in"/></method><method name="Hibernate"><arg type="b" direction="in"/></method>
<method name="SuspendWithFlags"><arg type="t" direction="in"/></method>
<method name="GetSessionByPID"><arg type="u" direction="in"/><arg type="o" direction="out"/></method><method name="GetSession"><arg type="s" direction="in"/><arg type="o" direction="out"/></method>
<method name="ListSessions"><arg type="a(susso)" direction="out"/></method><method name="ListSeats"><arg type="a(so)" direction="out"/></method>
<signal name="PrepareForSleep"><arg type="b"/></signal></interface>
<interface name="org.freedesktop.login1.Session"><property name="Seat" type="(so)" access="read"/><property name="Active" type="b" access="read"/><property name="Id" type="s" access="read"/><property name="Type" type="s" access="read"/><property name="LockedHint" type="b" access="read"/>
<method name="SetLockedHint"><arg type="b" direction="in"/></method><signal name="Lock"/><signal name="Unlock"/></interface>
<interface name="org.freedesktop.login1.Seat"><property name="CanMultiSession" type="b" access="read"/><property name="CanGraphical" type="b" access="read"/><property name="Id" type="s" access="read"/><property name="ActiveSession" type="(so)" access="read"/><property name="Sessions" type="a(so)" access="read"/></interface>
<interface name="org.freedesktop.DisplayManager.Seat"><property name="CanSwitch" type="b" access="read"/><method name="SwitchToGreeter"/></interface>
<interface name="org.freedesktop.DisplayManager"><property name="Seats" type="ao" access="read"/><property name="Sessions" type="ao" access="read"/></interface></node>'''
SE, SA = "/org/freedesktop/login1/session/_31", "/org/freedesktop/login1/seat/seat0"
V = GLib.Variant
P = {"Seat": V("(so)", ("seat0", SA)), "Active": V("b", True), "Type": V("s", "wayland"), "LockedHint": V("b", False), "CanMultiSession": V("b", True), "CanGraphical": V("b", True),
     "ActiveSession": V("(so)", ("1", SE)), "Sessions": V("a(so)", [("1", SE)]), "CanSwitch": V("b", True), "Seats": V("ao", ["/org/freedesktop/DisplayManager/Seat0"])}
def call(c, who, path, iface, name, args, inv):
    if name.startswith("Can"): inv.return_value(V("(s)", ("yes" if name in ("CanSuspend", "CanReboot", "CanPowerOff") else "na",))); return
    if name.startswith("GetSession"): inv.return_value(V("(o)", (SE,))); return
    if name == "ListSessions": inv.return_value(V("(a(susso))", ([("1", 1000, "user", "seat0", SE)],))); return
    if name == "ListSeats": inv.return_value(V("(a(so))", ([("seat0", SA)],))); return
    open(LOG, "a").write(f"{name} {args.print_(False)}\n"); inv.return_value(None)
def get(c, who, path, iface, name): return V("s", "1" if "ession" in iface else "seat0") if name == "Id" else P.get(name) if name != "Sessions" or iface.endswith("Seat") else V("ao", [])
c = Gio.DBusConnection.new_for_address_sync(sys.argv[1], Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION, None, None)
I = {i.name: i for i in Gio.DBusNodeInfo.new_for_xml(XML).interfaces}
for path, i in (("/org/freedesktop/login1", "login1.Manager"), (SE, "login1.Session"), ("/org/freedesktop/login1/session/self", "login1.Session"), ("/org/freedesktop/login1/session/auto", "login1.Session"), (SA, "login1.Seat"), ("/org/freedesktop/login1/seat/self", "login1.Seat"), ("/org/freedesktop/DisplayManager", "DisplayManager"), ("/org/freedesktop/DisplayManager/Seat0", "DisplayManager.Seat")):
    c.register_object(path, I["org.freedesktop." + i], call, get, None)
for n in ("org.freedesktop.login1", "org.freedesktop.DisplayManager"): Gio.bus_own_name_on_connection(c, n, 0, None, None)
GLib.MainLoop().run()
