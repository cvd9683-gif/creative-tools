# Regenerates Sources/Derby/HorseGeo.swift from the design system's horse (design/components/derby.js, GEO).
# Run from ai-companion/:  python3 desktop/Derby/gen-horse.py
import re, json
s = open('design/components/derby.js').read()
geo = json.loads(re.search(r'var GEO = (\{.*?\});\n', s).group(1))
out = ['// Generated from design/components/derby.js (GEO) by gen-horse.py. Don\'t edit by hand.', '',
       'enum HorseGeo {', '    struct Leg { let upper: String, lower: String, hoof: String }',
       '    struct Pose { let bob: Double, tilt: Double, tail: String, far: [Leg], near: [Leg] }']
def leg(l): return 'Leg(upper: "%s", lower: "%s", hoof: "%s")' % (l['upper'], l['lower'], l['hoof'])
out.append('    static let poses: [String: Pose] = [')
for k, v in geo.items():
    if k == '_shared': continue
    out.append('        "%s": Pose(bob: %s, tilt: %s, tail: "%s", far: [%s], near: [%s]),' % (k, v['bob'], v['tilt'], v['tail'], ', '.join(map(leg, v['far'])), ', '.join(map(leg, v['near']))))
out.append('    ]')
for k, v in geo['_shared'].items(): out.append('    static let %s = "%s"' % (k, v))
out.append('}')
open('desktop/Derby/Sources/Derby/HorseGeo.swift', 'w').write('\n'.join(out) + '\n')
