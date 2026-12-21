"""The Commodore 64 art set (drawn for Sandcastle RPG Maker, 2026-12-21): two sheets in the C64's 16 colours, 16 x 16, every pixel
twice as wide (the C64's multicolour), at most 3 colours and black in each 8 x 8 of a tile; the monsters as the C64's people sprites
(their own colour, dark grey and white shared). Writes Editor/Templates/C64: world.png, monsters.png, tiles.png (the terrain, the
map's tileset), one PNG a thing and a monster, art.json (what each is). Run: python tools/c64art/make_c64_art.py"""
import json, os, random
from PIL import Image
PAL = [0x000000,0xFFFFFF,0x68372B,0x70A4B2,0x6F3D86,0x588D43,0x352879,0xB8C76F,0x6F4F25,0x433900,0x9A6759,0x444444,0x6C6C6C,0x9AD284,0x6C5EB5,0x959595]
KEY = dict(zip('kwrcpgbyonRdmGBl', range(16)))
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'Editor', 'Templates', 'C64')
def rgba(i): c = PAL[i]; return (c >> 16, (c >> 8) & 255, c & 255, 255)
def img(rows):  # 16 rows of 8 wide pixels (a short one: filled with its last letter; missing rows: repeated from the top)
    rows = [(r + r[-1] * 8)[:8] for r in rows if r][:16]
    rows = (rows * 16)[:16]
    im = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch != '.': im.putpixel((2*x, y), rgba(KEY[ch])); im.putpixel((2*x+1, y), rgba(KEY[ch]))
    return im
def noise(seed, f):  # a terrain tile from a function of (x, y, random) -> colour letter
    r = random.Random(seed); return img([''.join(f(x, y, r) for x in range(8)) for y in range(16)])
G = lambda s: s.split()

# ---- the terrain (the map's tiles): opaque ----
terrain = [
 ('Grass', noise(1, lambda x,y,r: 'g' if (x*3+y*5+r.randrange(3)) % 7 == 0 else 'b' if (x*5+y*3+r.randrange(4)) % 9 == 0 else 'k')),
 ('Tall Grass', noise(2, lambda x,y,r: 'G' if (y + x) % 4 == 0 and r.random() < .8 else 'g' if r.random() < .45 else 'k')),
 ('Flowers', noise(3, lambda x,y,r: 'y' if r.random() < .06 else 'R' if r.random() < .05 else 'g' if (x*3+y*5) % 6 == 0 else 'k')),
 ('Sand', noise(4, lambda x,y,r: 'y' if r.random() < .7 else 'o' if r.random() < .6 else 'k')),
 ('Dirt Path', noise(5, lambda x,y,r: 'o' if r.random() < .55 else 'n' if r.random() < .7 else 'k')),
 ('Road', img(G('mmmmlmmm mlmmmmml mmmmmmmm dddddddd mmmlmmmm mmmmmmlm lmmmmmmm dddddddd mmmmmlmm mlmmmmmm mmmmmmmm dddddddd mmlmmmmm mmmmmmml mmmmlmmm dddddddd'))),
 ('Swamp', noise(7, lambda x,y,r: 'p' if r.random() < .2 else 'g' if r.random() < .3 else 'n' if r.random() < .5 else 'k')),
 ('Shallow Water', noise(8, lambda x,y,r: 'B' if (x + y // 2) % 4 == 0 and y % 3 == 0 else 'c' if r.random() < .08 else 'b')),
 ('Deep Water', noise(9, lambda x,y,r: 'B' if (x*2 + y) % 7 == 0 and y % 4 == 1 else 'b' if r.random() < .5 else 'k')),
 ('Lava', noise(10, lambda x,y,r: 'y' if (x + y) % 5 == 0 and r.random() < .7 else 'r' if r.random() < .55 else 'R')),
 ('Forest', img(G('kkkgkkkk kkgGgkkk kgGgggkk gggGgggk kgggggkk kkknkkkk kkknkkgk kkkkkgGg kgkkkgGg gGgkgggg gggkkgnk kgkkknkk knkkkkkk kkkkkgkk kkkkgGgk kkkkkkkk'))),
 ('Dense Forest', img(G('kgGgkgGg gGggggGg ggngggng kgnkgnkk gGgkgGgk gggggggg kgnkgnkg gGgkgGgg ggggggGg kgnkgnkk gGgkgGgk gggggggg kgnkgnkk gGgkgGgk gggggggg kgnkgnkk'))),
 ('Hills', img(G('kkkkkkkk kkkkkkkk kkkggkkk kkgGGgkk kgGggggk kkkkkkkk kkkkkkkk kkkkkggk gkkkgGGg Ggkggggg kkkkkkkk kkggkkkk kgGGgkkk gGggggkk kkkkkkkk kkkkkkkk'))),
 ('Mountains', img(G('kkkkkkkk kkkwkkkk kkwlwkkk kkllmkkk kllmmmkk kmlmmmmk lmmmdmmk kkkkkkkk kkkkkwkk kkkkwlmk kkkkllmm kkklmmmm kklmmdmm kmmmdmmm mmmddmmm kkkkkkkk'))),
 ('Snow Peaks', img(G('kkkkkkkk kkkwkkkk kkwwwkkk kwwwwlkk kwwllmkk wwlmmmmk wlmmmmmk kkkkkkkk kkkkkkkk kkkkwkkk kkkwwlkk kkwwllmk kwwlmmmm kwlmmmmm wlmmmmmm kkkkkkkk'))),
 ('Rocks', noise(16, lambda x,y,r: 'l' if (x % 4 == 1 and y % 6 == 2) else 'm' if (x % 4 in (1,2) and y % 6 in (2,3)) else 'd' if r.random() < .3 else 'k')),
 ('Brick Wall', img(G('GGGdGGGG gGGdgGGg ggGdggGg dddddddd GdGGGGdG gdgGGgdg gdggGgdg dddddddd GGGdGGGG gGGdgGGg ggGdggGg dddddddd GdGGGGdG gdgGGgdg gdggGgdg dddddddd'))),
 ('Stone Wall', img(G('lmmdlmmm mmmdmmmd mmmdmmmd dddddddd mdlmmmdl mdmmmmdm mdmmmmdm dddddddd lmmdlmmm mmmdmmmd mmmdmmmd dddddddd mdlmmmdl mdmmmmdm mdmmmmdm dddddddd'))),
 ('Wood Wall', img(G('onnoonno onnoonno onnoonno onnoonno onnoonno onnoonno onnoonno nnnnnnnn onnoonno onnoonno onnoonno onnoonno onnoonno onnoonno onnoonno nnnnnnnn'))),
 ('Wood Floor', img(G('ooooonoo ooooonoo nnnnnnnn oonooooo oonooooo nnnnnnnn ooooonoo ooooonoo nnnnnnnn oonooooo oonooooo nnnnnnnn ooooonoo ooooonoo nnnnnnnn oonooooo'))),
 ('Stone Floor', img(G('mmmmdmmm mlmmdmlm mmmmdmmm dddddddd mmdmmmmm mmdmlmmm lmdmmmml dddddddd mmmmdmmm mlmmdmmm mmmmdmlm dddddddd mmdmmmmm lmdmmmlm mmdmmmmm dddddddd'))),
 ('Carpet', img(G('rrrrrrrr rRRRRRRr rRyrryRr rRryyrRr rRryyrRr rRyrryRr rRRRRRRr rrrrrrrr rrrrrrrr rRRRRRRr rRyrryRr rRryyrRr rRryyrRr rRyrryRr rRRRRRRr rrrrrrrr'))),
 ('Bridge', img(G('nnnnnnnn oooooooo onooonoo oooooooo nnnnnnnn oooooooo ooonoooo oooooooo nnnnnnnn oooooooo onooonoo oooooooo nnnnnnnn oooooooo ooonoooo nnnnnnnn'))),
 ('Cave Floor', noise(24, lambda x,y,r: 'd' if r.random() < .35 else 'n' if r.random() < .15 else 'k')),
 ('Stairs Down', img(G('mmmmmmmm dddddddd kmmmmmmm kddddddd kkmmmmmm kkdddddd kkkmmmmm kkkddddd kkkkmmmm kkkkdddd kkkkkmmm kkkkkddd kkkkkkmm kkkkkkdd kkkkkkkm kkkkkkkd'))),
 ('Stairs Up', img(G('kkkkkkkl kkkkkkkm kkkkkklm kkkkkkmm kkkkklmm kkkkkmmm kkkklmmm kkkkmmmm kkklmmmm kkkmmmmm kklmmmmm kkmmmmmm klmmmmmm kmmmmmmm lmmmmmmm dddddddd'))),
 ('Ladder', img(G('kokkkkok konooook kokkkkok kokkkkok kokkkkok konooook kokkkkok kokkkkok kokkkkok konooook kokkkkok kokkkkok kokkkkok konooook kokkkkok kokkkkok'))),
 ('Black', img(G('kkkkkkkk '*16))),
]
# ---- the things: transparent where the ground shows; (name, kind, value, grid) - kind: what the Object Editor makes ----
things = [
 ('Door','Door',0,'onnnnnno onoooono onoooono onoooono onoooono onoooono onoooono ono oyono'.replace('ono oyono','onooooyo')+' onoooono onoooono onoooono onoooono onoooono onoooono onoooono nnnnnnnn'),
 ('Locked Door','Door',1,'onnnnnno onoooono onoooono onoooono onoooono onoooono onoooono onooooyo onoooodo onoooono onoooono onoooono onoooono onoooono onoooono nnnnnnnn'),
 ('Window','Junk',0,'dddddddd dBBdBBBd dBBdBBBd dBwdBBBd dddddddd dBBdBBBd dBBdBBBd dBBdBBBd dddddddd ........ ........ ........ ........ ........ ........ ........'),
 ('Chest','Container',0,'........ ........ ........ ........ ........ .nnnnnn. nooooon. noooooon nnnnyynn noooyyon noooooon noooooon noooooon nnnnnnnn ........ ........'.replace('nooooon.','noooooon')),
 ('Table','Junk',0,'........ ........ ........ ........ ........ nnnnnnnn oooooooo oooooooo nnnnnnnn n......n n......n n......n n......n n......n ........ ........'),
 ('Chair','Junk',0,'........ ........ ..n..... ..n..... ..n..... ..n..... ..n..... ..nnnnn. ..ooooo. ..n...n. ..n...n. ..n...n. ..n...n. ........ ........ ........'),
 ('Bed','Junk',0,'........ nn....nn nwwwwwwn nwwwwwwn nrrrrrrn nrRrrRrn nrrrrrrn nrRrrRrn nrrrrrrn nrRrrRrn nrrrrrrn nrrrrrrn nnnnnnnn n......n ........ ........'),
 ('Barrel','Junk',0,'........ ........ ..nnnn.. .noooon. .dddddd. .noooon. .noooon. .noooon. .dddddd. .noooon. .noooon. .noooon. .dddddd. ..nnnn.. ........ ........'),
 ('Crate','Junk',0,'........ ........ ........ nnnnnnnn noooooon nonnnnon nnonnonn nooonoon nooonoon nnonnonn nonnnnon noooooon nnnnnnnn ........ ........ ........'),
 ('Bookshelf','Junk',0,'nnnnnnnn nrbgyrbn nrbgyrbn nnnnnnnn nyrgbyrn nyrgbyrn nnnnnnnn nbgrybgn nbgrybgn nnnnnnnn ngyrbgyn ngyrbgyn nnnnnnnn n......n ........ ........'),
 ('Fountain','Junk',0,'........ ...BB... ..B..B.. ....B... ...ll... ..dlld.. ...ll... .lllllll lBBBBBBl lBcBBcBl lBBBBBBl .lllllll ..dddd.. ........ ........ ........'),
 ('Wall Torch','LightSource',0,'........ ...y.... ..yRy... ..RyR... ...R.... ...n.... ...n.... ..dnd... ...d.... ........ ........ ........ ........ ........ ........ ........'),
 ('Lamp Post','LightSource',0,'..dddd.. ..dyyd.. ..yyyy.. ..dyyd.. ..dddd.. ...dd... ...dd... ...dd... ...dd... ...dd... ...dd... ...dd... ...dd... ..dddd.. .dddddd. ........'),
 ('Sign','Junk',0,'........ ........ nnnnnnnn noooooon onkkkkoo onoooono onkkkooo noooooon nnnnnnnn ...nn... ...nn... ...nn... ...nn... ..nnnn.. ........ ........'),
 ('Well','Junk',0,'........ .nnnnnn. .n....n. .n....n. .n.dd.n. ...dd... .lmmmml. lmmmmmml mdbbbbdm mbbbbbbm mmbbbbmm .mmmmmm. ..llll.. ........ ........ ........'),
 ('Anvil','Junk',0,'........ ........ ........ ........ ........ ........ mmmmmmm. dmmmmmmm ..dmmd.. ...dd... ...dd... ..dmmd.. .dddddd. ........ ........ ........'),
 ('Statue','Junk',0,'...ll... ..lwwl.. ..llll.. ...ll... .llmmll. l.lmml.l l.lmml.l ..lmml.. ..l..l.. ..l..l.. ..l..l.. .mmmmmm. .dddddd. mmmmmmmm dddddddd ........'),
 ('Grave','Junk',0,'........ ........ ..llll.. .llllll. .lldmll. .lddddl. .lldmll. .lldmll. .llllll. .llllll. .llllll. nnnnnnnn noooooon nnnnnnnn ........ ........'),
 ('Shrine','Junk',0,'...yy... ..yyyy.. ...yy... ...yy... lllllllll'[:-1]+' lmmmmmml lmBBBBml lmBwwBml lmBBBBml lmmmmmml lmmmmmml llllllll dddddddd ........ ........ ........'),
 ('Campfire','LightSource',0,'........ ........ ........ ........ ...y.... ..yRy... ..RyR.y. .RyyyRy. .RRyRRR. ..RRRR.. .nonon.. nonnonon .nonnon. ........ ........ ........'),
 ('Sword','Weapon',8,'.......l ......lw .....lw. ....lw.. ...lw... ..lw.... .lw..... yyw..... .yy..... nny..... nn.y.... ........ ........ ........ ........ ........'),
 ('Axe','Weapon',9,'..lll... .lwwll.. .lwwlll. .lw.nll. ....n.l. ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ........ ........'),
 ('Mace','Weapon',7,'...dd... ..dlld.. .dllwld. ..dlld.. ...dd... ...n.... ...n.... ...n.... ...n.... ...n.... ...n.... ...n.... ..nnn... ........ ........ ........'),
 ('Dagger','Weapon',4,'........ ........ ........ .......l ......lw .....lw. ....lw.. ..ylw... ...y.... ..ny.... .nn.y... ........ ........ ........ ........ ........'),
 ('Bow','Weapon',6,'..nn.... ..n.w... ..n..w.. ...n..w. ...n..w. ....n.w. ....n.w. ....n.w. ....n.w. ....n.w. ...n..w. ...n..w. ..n..w.. ..n.w... ..nn.... ........'),
 ('Staff','Weapon',5,'....B... ...BwB.. ....B... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ........'),
 ('Spear','Weapon',8,'....l... ...lwl.. ...lwl.. ....l... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ....n... ........'),
 ('Shield','Armour',2,'........ .dddddd. dlllllld dlrrrrld dlrwwrld dlrwwrld dlrrrrld dlllllld .dlllld. ..dlld.. ...dd... ........ ........ ........ ........ ........'),
 ('Helmet','Armour',1,'........ ........ ........ ..llll.. .lwllll. .llllll. .llllll. .ldkkdl. .l.kk.l. .l....l. ........ ........ ........ ........ ........ ........'),
 ('Leather Armour','Armour',2,'........ ..n..n.. .nonnon. noooooon noooooon .noooon. .noooon. .nooyon. .noooon. .noooon. .nnnnnn. ........ ........ ........ ........ ........'),
 ('Chain Mail','Armour',4,'........ ..l..l.. .lmllml. lmlmlmll lmlmlmll .lmlmll. .lmlmll. .lmlmll. .lmlmll. .lmlmll. .llllll. ........ ........ ........ ........ ........'),
 ('Healing Potion','Food',10,'........ ........ ........ ...nn... ...ww... ...ll... ..lRRl.. .lRwRRl. .lRRRRl. .lrRRrl. ..lrrl.. ........ ........ ........ ........ ........'),
 ('Mana Potion','Junk',0,'........ ........ ........ ...nn... ...ww... ...ll... ..lBBl.. .lBwBBl. .lBBBBl. .lbBBbl. ..lbbl.. ........ ........ ........ ........ ........'),
 ('Scroll','Junk',0,'........ ........ ........ .nyyyyn. .wyyyyw. ..ykkky. ..yyyyy. ..ykkky. ..yyyyy. ..ykky.. ..yyyyy. .wyyyyw. .nyyyyn. ........ ........ ........'),
 ('Key','Key',0,'........ ........ ........ ........ ..yyy... .y...y.. .y...y.. ..yyy... ...y.... ...y.... ...yy... ...y.... ...yy... ........ ........ ........'),
 ('Gold','Money',1,'........ ........ ........ ........ ........ ...y.... ..yyy... .yywyy.. ..yyy... .yy.yy.. yyywyyy. yyyyyyy. .yyyyy.. ........ ........ ........'),
 ('Bread','Food',10,'........ ........ ........ ........ ........ ..oooo.. .oyyyyo. oyyyyyyo oyoyyoyo oyyyyyyo .oooooo. ........ ........ ........ ........ ........'),
 ('Ring','Junk',0,'........ ........ ........ ........ ...B.... ..BwB... ...B.... ..yyy... .y...y.. .y...y.. .y...y.. ..yyy... ........ ........ ........ ........'),
 ('Gem','Junk',0,'........ ........ ........ ........ ........ ..pppp.. .pwBBpp. ppBBBBpp .ppBBpp. ..pppp.. ...pp... ........ ........ ........ ........ ........'),
 ('Torch','LightSource',0,'...y.... ..yRy... ..RyR... ...R.... ...n.... ...n.... ...n.... ...n.... ...n.... ...n.... ...n.... ........ ........ ........ ........ ........'),
 ('Reagent Bag','Reagent',0,'........ ........ ........ ........ ...nn... ..n..n.. ..nnnn.. .noooon. noooooon noooyoon noooooon .nnnnnn. ........ ........ ........ ........'),
]
# ---- the monsters and people (the C64's sprites): their own colour, d dark grey and w white shared; (name, hit points, strength, hostile, grid) ----
monsters = [
 ('Rat',4,2,True,'........ ........ ........ ........ ........ ........ ........ ......dd .....dwd .mmmmmmm mmmmmmmm .mmmmmm. .d.d.d.. ........ ........ d.......'.replace('d.......','dddd....')),
 ('Bat',6,3,True,'........ ........ d......d dd....dd ddd..ddd dddddddd .dwddwd. ..dwwd.. ..dddd.. ...dd... ........ ........ ........ ........ ........ ........'),
 ('Giant Spider',12,5,True,'........ ........ d......d .d.dd.d. ..dpppd. dd.pppp.dd'[:-2].replace('dd.pppp.','dpppppppd'[:8])+' .dpwwpd. d.pppppd ..pppp.. .d.pp.d. d..dd..d ........ ........ ........ ........ ........'),
 ('Snake',8,4,True,'........ ........ ........ .....gg. ....gwgd ....ggg. ...gg... ..gg.... .gg..... .gg..... ..ggg... ....ggg. ......gg .gggggg. ........ ........'),
 ('Slime',10,3,True,'........ ........ ........ ........ ........ ........ ...GG... ..GGGG.. .GwGGwG. .GdGGdG. GGGGGGGG GGGGGGGG .GGGGGG. ........ ........ ........'),
 ('Skeleton',14,5,True,'...ll... ..dlld.. ..llll.. ...ll... .lllll.. l.dld.l. l.lll.l. ..dld... ..lll... ...l.... ..l.l... ..l.l... ..l.l... .ll.ll.. ........ ........'),
 ('Zombie',16,6,True,'...gg... ..gddg.. ..wggw.. ...gg... .ggnngg. g.nnnn.g g.nnnn.. ..nnnn.. ..nnnn.. ..n..n.. ..g..g.. ..g..g.. .gg..gg. ........ ........ ........'),
 ('Ghost',14,5,True,'...ll... ..llll.. .llllll. .llllll. .llllll. llllllll llllllll llllllll llllllll llllllll l.ll.ll. ........ ........ ........ ........ ........'),
 ('Orc',18,7,True,'...gg... ..gddg.. ..wggw.. ..gddg.. .ddddd.. gddddddg g.dddd.g g.dddd.g ..dddd.. ..d..d.. ..d..d.. ..g..g.. .gg..gg. ........ ........ ........'),
 ('Troll',30,10,True,'..nnnn.. .nddddn. .wnnnnw. .nnwwnn. nnnnnnnn n.nnnn.n n.nnnn.n n.nnnn.n ..nnnn.. ..nnnn.. ..n..n.. ..n..n.. .nn..nn. nnn..nnn ........ ........'),
 ('Wolf',12,5,True,'........ ........ ........ ........ d......d dd....dd .mmmmmwd mmmmmmmd mmmmmmm. mmmmmmm. .m.m..m. .m.m..m. .d.d..d. ........ ........ ........'),
 ('Bear',26,9,True,'........ ........ .n....n. .nnnnnn. .wnnnnw. .nnddnn. nnnnnnnn nnnnnnnn nnnnnnnn nnnnnnnn nnnnnnnn .nn..nn. .nn..nn. .dd..dd. ........ ........'),
 ('Gargoyle',24,8,True,'d......d dd.mm.dd ddwmmwdd .dmmmmd. ..mmmm.. .mmmmmm. m.mmmm.m m.mmmm.m ..mmmm.. ..m..m.. ..m..m.. .mm..mm. ........ ........ ........ ........'),
 ('Daemon',40,12,True,'.r....r. .r.rr.r. ..rrrr.. ..wrrw.. ..rddr.. .rrrrrr. r.rrrr.r r.rrrr.r ..rrrr.. d.rrrr.d dd.rr.dd ..r..r.. ..r..r.. .rr..rr. ........ ........'),
 ('Dragon',60,15,True,'.....rr. ....rwrr ....rrr. d..rr... dd.rr... ddrrrrr. .rrrrrrr .rrrrrrr ..rrrrr. ..r...r. ..r...r. .rr..rr. ........ ........ ........ ........'),
 ('Wisp',10,4,True,'........ ........ ........ ........ ...BB... ..BwwB.. .BwwwwB. ..BwwB.. ...BB... ........ ........ ........ ........ ........ ........ ........'),
 ('Sea Serpent',30,10,True,'........ ....cc.. ...cwcc. ...ccd.. ..cc.... ..cc.... ...cc... ....cc.. ..cccc.. .cc..cc. cc....cc ........ ........ ........ ........ ........'),
 ('Mage',20,6,True,'...pp... ..pppp.. ..wppw.. ..pddp.. .pppppp. pppppppp ppppppp. .pppppp. .pppppp. .pppppp. .pppppp. pppppppp ........ ........ ........ ........'.replace('ppppppp.','pppppppp')),
 ('Guard',30,8,False,'..llll.. .llllll. ..dood.. ..oooo.. .llllll. bbllllbb b.llll.b b.llll.b ..llll.. ..b..b.. ..b..b.. ..d..d.. .dd..dd. ........ ........ ........'),
 ('Villager',10,3,False,'...nn... ..nnnn.. ..dood.. ..oooo.. ...oo... .gggggg. g.gggg.g g.gggg.g ..gggg.. ..n..n.. ..n..n.. ..n..n.. .dd..dd. ........ ........ ........'),
 ('Villager Woman',10,3,False,'..oooo.. .oooooo. .odoodo. .oooooo. ..oooo.. .RRRRRR. R.RRRR.R R.RRRR.R .RRRRRR. RRRRRRRR RRRRRRRR ..w..w.. .dd..dd. ........ ........ ........'),
 ('Merchant',12,3,False,'..yyyy.. .yyyyyy. ..dood.. ..oooo.. ...oo... .yyyyyy. y.yyyy.y y.yyyy.y ..yyyy.. ..yyyy.. ..d..d.. ..d..d.. .dd..dd. ........ ........ ........'),
 ('Bard',12,3,False,'..BBBB.. .BBBBBB. ..dood.. ..oooo.. ...oo... .BBBBBB. B.BBBB.B B.BBBB.B ..BBBB.. ..B..B.. ..B..B.. ..d..d.. .dd..dd. ........ ........ ........'),
 ('King',40,8,False,'.y.y.y.. .yyyyy.. ..dood.. ..oooo.. ...oo... .pppppp. pypppppy p.pppp.p .pppppp. pppppppp pppppppp ..w..w.. .dd..dd. ........ ........ ........'),
 ('Child',6,1,False,'........ ........ ........ ...nn... ..nnnn.. ..dood.. ..oooo.. ...oo... ..cccc.. .c.cc.c. ...cc... ..c..c.. ..c..c.. ..d..d.. ........ ........'),
 ('Beggar',8,2,False,'...dd... ..dddd.. ..dood.. ..oooo.. ...oo... .nnnnnn. n.nnnn.n n.nnnn.. ..nnnn.. ..n..n.. ..n..n.. ..n..n.. .dd..dd. ........ ........ ........'),
]
def tidy(s):
    rows = [(r + '........')[:8] for r in s.split()][:16]
    return rows + ['........'] * (16 - len(rows))
for d in ('things', 'monsters', 'tiles'): os.makedirs(os.path.join(OUT, d), exist_ok=True)
def sheet(pics, cols, name):
    rows = (len(pics) + cols - 1) // cols
    sh = Image.new('RGBA', (cols * 16, rows * 16), (0, 0, 0, 0))
    for i, p in enumerate(pics): sh.paste(p, (i % cols * 16, i // cols * 16))
    sh.save(os.path.join(OUT, name)); return sh
tiles = [p for _, p in terrain]
sheet(tiles, 8, 'tiles.png')
thingpics = []
manifest = {'tiles': [], 'things': [], 'monsters': []}
for i, (n, p) in enumerate(terrain): # the tileset: one frame a tile (the Map Editor's tiles are a sprite's frames)
    fn = '%02d_%s.png' % (i, n.lower().replace(' ', '_')); p.save(os.path.join(OUT, 'tiles', fn)); manifest['tiles'].append({'name': n, 'file': 'tiles/' + fn})
for name, kind, value, grid in things:
    p = img(tidy(grid)); thingpics.append(p); fn = name.lower().replace(' ', '_') + '.png'; p.save(os.path.join(OUT, 'things', fn))
    manifest['things'].append({'name': name, 'kind': kind, 'value': value, 'file': 'things/' + fn})
monpics = []
for name, hp, st, hostile, grid in monsters:
    p = img(tidy(grid)); monpics.append(p); fn = name.lower().replace(' ', '_') + '.png'; p.save(os.path.join(OUT, 'monsters', fn))
    manifest['monsters'].append({'name': name, 'hits': hp, 'strength': st, 'hostile': hostile, 'file': 'monsters/' + fn})
# sheet 1: the world (terrain, then the things on grass); sheet 2: the monsters on black
grass = terrain[0][1]
def on(ground, p): g = ground.copy(); g.alpha_composite(p); return g
sheet(tiles + [on(grass, p) for p in thingpics], 8, 'world.png')
sheet([on(Image.new('RGBA', (16, 16), (0, 0, 0, 255)), p) for p in monpics], 8, 'monsters.png')
json.dump(manifest, open(os.path.join(OUT, 'art.json'), 'w'), indent=1)
print(len(terrain), 'tiles,', len(things), 'things,', len(monsters), 'monsters ->', os.path.abspath(OUT))
