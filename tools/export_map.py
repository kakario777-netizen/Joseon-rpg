# 웹 버전의 맵 생성 결과를 고도용 JSON으로 내보냄 (브라우저에서 buildMap 실행)
#   python3 tools/export_map.py
import asyncio, json, os
from playwright.async_api import async_playwright
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page()
        await pg.goto(f'file://{ROOT}/web/index.html'); await pg.wait_for_timeout(1500)
        for mid in ('tamra', 'cave1', 'cave2'):
            m = await pg.evaluate('''(id) => { const B = buildMap(id), M = B.M;
              return { id, name: M.name, w: M.w, h: M.h, type: M.type, tiles: B.tiles.flat(), block: B.block.flat().map(v => v ? 1 : 0),
                deco: B.deco.map(d => [d.k, +d.x.toFixed(2), +d.y.toFixed(2)]), portals: B.portals, village: M.village || null, spawn: M.spawn || null,
                zones: B.zones.map(z => ({ name: z.name, x: z.x, y: z.y, w: z.w, h: z.h, mobs: z.mobs, all: !!z.all, avoid: z.avoid || null })),
                npcs: B.npcs.map(n => ({ id: n.id, name: n.name, x: n.x, y: n.y, quest: !!n.quest, sells: n.sells || [] })) }; }''', mid)
            json.dump(m, open(f'{ROOT}/godot/data/map_{mid}.json', 'w'), ensure_ascii=False, separators=(',', ':'))
            print(mid, m['w'], m['h'], len(m['deco']))
        data = await pg.evaluate('(() => { const d = JSON.parse(JSON.stringify(DATA)); delete d.maps; d.quests = QUESTS; d.class_info = CLASS_INFO; d.stat_names = STAT_NAMES; return d; })()')
        json.dump(data, open(f'{ROOT}/godot/data/game_data.json', 'w'), ensure_ascii=False, indent=1)
        await b.close()
asyncio.run(main())
