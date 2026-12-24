# 목록 원본: 여기에 한 줄 추가하고 python3 pixellab/icons.py 를 돌리면 icons.json이 만들어진다
import json
STYLE = ("Single inventory item icon for a dark 1990s Korean MMORPG in the look of classic Lineage: detailed pixel art with pre-rendered 3D-like shading, "
 "muted, slightly desaturated earthy realistic colors, thin dark outline, light from the upper left, one object only, centered, drawn as large as possible so it spans the full frame height or width with only a 3 pixel margin, "
 "clear silhouette readable at small size. Transparent background, no ground shadow, no glow around it, no frame, no text, no letters, not cute, not cartoon. The item: ")
I = dict(
 # 무기: 손잡이 왼쪽 아래, 끝은 오른쪽 위
 bisu="a short straight Korean dagger, plain steel blade pointing to the upper right, black wrapped handle with small brass pommel at the lower left",
 wood_sword="an old worn Joseon hwando sabre, slightly curved dull blade with rust spots and nicks, pointing to the upper right, faded brown cloth grip, frayed small tassel, at the lower left",
 hwando="a Joseon hwando sabre, slightly curved clean steel blade pointing to the upper right, round brass guard, black wrapped grip with a red tassel at the lower left",
 ssangsudo="a long two-handed Korean straight-edged great sword ssangsudo, wide long steel blade pointing to the upper right, brass cross guard, long dark brown two-hand grip at the lower left",
 silver_sword="an elegant double-edged silver sword, bright cold silver blade pointing to the upper right, engraved white silver hilt and guard at the lower left",
 sain_geom="the Korean ceremonial tiger sword sain-geom, straight dark steel double-edged blade inlaid with small gold star constellations, pointing to the upper right, ornate gold guard, jade ring and red tassel on the grip at the lower left",
 cheoltoe="a Korean iron mace cheoltoe, heavy round studded dark iron ball head at the upper right, short dark red wooden shaft to the lower left",
 hyeopdo="a Korean glaive hyeopdo, polearm with a broad single-edged steel blade at the upper right, red wooden shaft running diagonally to the lower left",
 woldo="a Korean guandao glaive woldo: long dark wooden shaft running diagonally from the lower left, topped at the upper right by one broad heavy curved cleaver-like steel blade that continues in the same direction as the shaft, like a big sabre blade on a pole, small brass collar and red tassel where they join. Not a scythe, not a sickle, not an axe",
 # 방패
 wood_shield="a round wooden shield, planks painted with a faded red swirl, dark iron rim with rivets and a round iron boss in the middle, front view",
 iron_shield="a rectangular iron shield with rounded corners, embossed roaring tiger face, riveted iron rim, front view",
 black_shield="a rectangular shield of cracked black iron with an embossed fierce horned demon face with dim red eyes, front view",
 # 갑옷·옷
 cloth_armor="a worn ochre-brown Joseon cheollik robe of coarse cotton with wide sleeves and pleated skirt, laid out flat, front view",
 dopo="a white Joseon dopo scholar robe with wide sleeves and a dark red waist cord, laid out flat, front view",
 leather="a sleeveless brown leather Joseon dujeong vest armor covered with rows of small dark iron studs, three front clasps, dull dark brown, front view",
 swaeja="a short sleeved iron chainmail shirt, grey interlocked rings, ragged lower edge, front view",
 iron_armor="a Joseon dujeonggap coat armor, dark red cloth with rows of brass studs and iron shoulder plates, front view",
 duseok="a Joseon duseokringap scale armor, overlapping polished brass scales with red trim and brass shoulder guards, front view",
 yongrin="a legendary dragon scale armor, deep blue shimmering scales with gold trim and a gold dragon emblem on the chest, front view",
 # 투구
 tugu="a plain Joseon iron helmet, round riveted iron bowl with small top spike and brown studded leather neck flaps, front view",
 jeonrip="a Joseon military felt hat jeonrip, black round crown and wide brim, a peacock feather and a red tassel on top, slightly from above",
 bonghwang="an ornate Joseon general helmet, dark iron bowl with a gold phoenix on the front, gold trim, red horsehair plume on top, studded neck flaps, front view",
 # 장갑·신·망토
 leather_glove="a pair of brown leather gloves with stitched seams and tied cuffs",
 iron_glove="a pair of iron vambraces, curved steel forearm plates with straps",
 jipsin="a pair of traditional Korean straw shoes jipsin, woven golden straw slippers with closed rounded woven toe and rope loops along the sides and heel, seen from above at an angle, not flip-flops",
 leather_boots="a pair of black leather Joseon mokhwa boots with thick white-brown soles, standing",
 leather_cloak="a ragged brown leather cloak with a brass ring clasp at the collar, front view",
 # 장신구
 str_ring="a thick bronze ring with a large oval blood-red ruby and flame engravings, three quarter view",
 hp_ring="a silver ring with a large oval green jade stone and cloud engravings, three quarter view",
 guard_ring="a gold ring with a large oval deep blue lapis stone and scroll engravings, three quarter view",
 dok_ring="a heavy dark iron ring shaped as a fierce dokkaebi goblin face with small yellow eyes, three quarter view",
 jade_norigae="a Korean norigae pendant hanging vertically: brass hook, dark red knot, three pale green jade butterflies, long red silk tassel at the bottom",
 tiger_norigae="a Korean norigae pendant hanging vertically: brass hook, dark blue knot, two curved ivory tiger claws set in silver, long navy silk tassel at the bottom",
 # 물약
 potion_s="a small round white porcelain medicine jar, mouth covered with white cloth tied with a red cord bow, front view",
 potion_m="a medium celadon green glazed medicine jar, cloth cover tied with a red cord, dark red syrup dripping at the rim, front view",
 potion_l="a gourd-shaped clear glass bottle filled with bright red-orange liquid, cloth stopper tied with a red cord, front view",
 haste="a round-bottomed long-neck glass bottle filled with bright green swirling liquid, cloth stopper tied with a red cord, front view",
 # 부적: 세로로 긴 종이 한 장
 ench_wpn="a vertical rectangular paper Korean talisman, about 24 pixels wide and 44 pixels tall, slightly torn edges, front view, tan yellow old paper, with only one big simple upright sword drawn in bold dark red ink in the middle, nothing else on the paper",
 ench_arm="a tall narrow vertical yellow paper Korean talisman, one simple bold red ink drawing of a round shield in the middle, slightly torn edges, front view",
 bless_wpn="a vertical rectangular paper Korean talisman, about 24 pixels wide and 44 pixels tall, slightly torn edges, front view, bright gold paper with a shiny ornate darker gold border, with only one big simple upright sword drawn in bold dark brown in the middle, nothing else on the paper",
 bless_arm="a vertical rectangular paper Korean talisman, about 24 pixels wide and 44 pixels tall, slightly torn edges, front view, bright gold paper with a shiny ornate darker gold border, with only one big simple round shield with a center boss drawn in bold dark brown in the middle, nothing else on the paper",
 identify="a vertical rectangular paper Korean talisman, about 24 pixels wide and 44 pixels tall, slightly torn edges, front view, pale grey-white paper, with only one big simple open human eye drawn in bold red ink across the middle, round iris, nothing else on the paper",
 teleport="a tall narrow vertical pale blue paper Korean talisman, one simple bold red ink spiral in the middle, front view",
 return_tal="a tall narrow vertical tan paper Korean talisman, one simple bold red ink drawing of a tiled roof pavilion gate in the middle, front view",
 uncurse="a tall narrow vertical pale green paper Korean talisman, one simple bold red ink drawing of a broken chain in the middle, front view",
 # 음식·돈
 jumeokbap="one triangular white rice ball with a dark green seaweed strip wrapped around the bottom, front view",
 tteok="three flat round dark green Korean mugwort rice cakes stacked in a small pile, two below and one on top, dusted with yellow soybean powder",
 gogi="one chunk of raw dark red game meat with white fat marbling and a single pale bone sticking out to the upper right",
 yeopjeon="three large old round flat brass Korean coins overlapping in a small pile seen from the front, each coin clearly shows one square hole in its center, a short brown straw cord beside them",
)
json.dump({"style": STYLE, "size": 48, "ref": "hwando", "items": I}, open("pixellab/icons.json", "w"), ensure_ascii=False, indent=1)
print(len(I))
