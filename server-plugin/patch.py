import sys,struct,zipfile
import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from cp import parse
P='io/github/theodoremeyer/simplevoicegeyser/'
T={
'core/commands/Command.class':[("Unknown subcommand. Try /svg help","Perintah tidak dikenal. Coba /svg help")],
'core/commands/svg/CreateGroupCommand.class':[
 ("Only players can create groups.","Hanya pemain yang bisa membuat grup."),
 ("You do not have permission to create groups.","Kamu tidak punya izin membuat grup."),
 ("You don't have permission to create this group.","Kamu tidak punya izin membuat grup ini."),
 ("Failed to create svg group.","Gagal membuat grup voice."),
 ("Group '\x01' created successfully.","Grup '\x01' berhasil dibuat.")],
'core/commands/svg/HelpCommand.class':[
 ("\x01Commands","\x01Perintah"),
 ("/svg pswd <password> \x01- Set your voice chat password","/svg pswd \x01- Buat sandi voice (Bedrock: muncul form)"),
 ("[-t type] [-p password] [-ps] \x01- Create a voice chat svg","[-t tipe] [-p sandi] [-ps] \x01- Buat grup voice"),
 ("/svg jgroup <name> [password] \x01- Join a voice chat svg","/svg jgroup <nama> [sandi] \x01- Masuk grup voice"),
 ("\x01- Leave your current svg","\x01- Keluar dari grup voice"),
 ("\x01- Show this help menu","\x01- Tampilkan bantuan ini"),
 ("\x01- Reload the plugin","\x01- Muat ulang plugin"),
 ("\x01- Check for a update on modrinth","\x01- Cek pembaruan di Modrinth")],
'core/commands/svg/JoinGroupCommand.class':[
 ("Only players can join groups.","Hanya pemain yang bisa masuk grup."),
 ("Usage: /svg jgroup <name> [password]","Cara pakai: /svg jgroup <nama> [sandi]"),
 ("Failed to join svg. Check name and password.","Gagal masuk grup. Cek nama dan sandinya."),
 ("Joined svg '\x01'.","Masuk grup '\x01'.")],
'core/commands/svg/LeaveGroupCommand.class':[("Only players can leave groups.","Hanya pemain yang bisa keluar grup.")],
'core/commands/svg/PswdCommand.class':[
 ("Only players can set their password.","Hanya pemain yang bisa membuat sandi."),
 ("Usage: /svg pswd <password>","Cara pakai: /svg pswd <sandi> confirm")],
'core/data/PlayerVcPswd.class':[
 ("Password must be between 8 and 32 characters.","Sandi harus 8 sampai 32 karakter."),
 ("Password set successfully.","Sandi voice berhasil dibuat! Sekarang masuk lewat aplikasi TunderCraft Voice.")],
'core/geyser/FormHandler.class':[
 ("Simple Voice Chat (SVG)","Voice Chat TunderCraft"),
 ("Set SVG Password","Buat Sandi Voice"),
 ("Password (between 8-32 characters)","Sandi (8-32 karakter)"),
 ("Admin Menu","Menu Admin"),
 ("Player Not in Group","Tidak sedang di grup"),
 ("Work in progress","Belum tersedia"),
 ("Create a Group","Buat Grup"),
 ("password (Optional)","sandi (opsional)"),
 ("Group Type","Tipe Grup"),
 ("Join Group","Masuk Grup"),
 ("Reload Config","Muat Ulang Config"),
 ("Check for Updates","Cek Pembaruan"),
 ("Select a command to execute.","Pilih menu.")],
'core/managers/GroupManager.class':[
 ("[SVG] You left your group.","[SVG] Kamu keluar dari grup."),
 ("Group \x01already exists.","Grup \x01sudah ada."),
 ("You do not have permission to join groups.","Kamu tidak punya izin masuk grup."),
 ("You left group: ","Kamu keluar dari grup: ")],
'spigotmc/impl/SvgCommand.class':[
 ("Unable to find the SvgPlayer instance for you. Please try again.","Data pemain belum siap. Coba lagi."),
 ("Please add 'confirm' to the end of the command to confirm this command execution.","Kalau tetap lewat perintah, tambahkan kata confirm di akhir: /svg pswd <sandi> confirm"),
 ("WARNING: Passwords entered through this command may appear in console/logs. For safer setup, use /svg pswd without arguments if you are bedrock.","PERINGATAN: sandi yang diketik di perintah bisa terlihat di log. Lebih aman ketik /svg pswd saja, nanti muncul form.")],
}
# "Set Password" button separately (exact constant, avoid matching "Set SVG Password")
EXACT={'core/geyser/FormHandler.class':[("Set Password","Buat Sandi"),("Group Name","Nama Grup")]}
def patch(b,subs,exact):
    cps,end=parse(b)
    reps={}
    for old,new in subs:
        o=old.encode(); hits=[c for c in cps if o in c[2]]
        assert len(hits)==1,(old,len(hits))
        off,l,s=hits[0]; s=reps.get(off,s); assert s.count(o)==1,old
        reps[off]=s.replace(o,new.encode())
    for old,new in exact:
        hits=[c for c in cps if c[2]==old.encode()]
        assert len(hits)==1,(old,len(hits)); reps[hits[0][0]]=new.encode()
    out=bytearray(); last=0
    for off,l,s in cps:
        if off in reps:
            out+=b[last:off]+b'\x01'+struct.pack('>H',len(reps[off]))+reps[off]; last=off+3+l
    out+=b[last:]; return bytes(out)
src,dst=sys.argv[1],sys.argv[2]
zi=zipfile.ZipFile(src); zo=zipfile.ZipFile(dst,'w',zipfile.ZIP_DEFLATED)
done=set()
for info in zi.infolist():
    d=zi.read(info.filename); k=info.filename[len(P):] if info.filename.startswith(P) else None
    if k in T or k in EXACT:
        d=patch(d,T.get(k,[]),EXACT.get(k,[])); done.add(k)
    zo.writestr(info,d)
zo.close()
assert done==set(T)|set(EXACT),set(T)-done
print("ok",len(done),"kelas")
