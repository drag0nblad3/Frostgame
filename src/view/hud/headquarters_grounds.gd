class_name HeadquartersGrounds
extends RefCounted
## Cosmetic grounds assembled from the existing save. No new costs, RNG,
## timers, nodes per building, or campaign fields.
const SLOTS:=["kennel","giant_cauldron","enchanters_workshop","crystal_ball","scriptorium","celestial_telescope","summoning_circle","carrier_pigeons","arcane_candle","summoning_candle","sarcophagus_of_healing"]
# Each motif is drawn in a 60 x 56 local coordinate system.
const MOTIFS:={
	"kennel":'<path d="M5 26L26 10 48 26V45H5Z" fill="#665146"/><path d="M1 27L26 7 52 27 45 27 26 14 8 27Z" fill="#cadde2"/><path d="M20 45V33Q26 24 32 33V45Z" fill="#26343c"/><path d="M39 39H59M41 32V47M49 32V47M57 32V47" stroke="#605348" fill="none"/>',
	"giant_cauldron":'<path d="M10 43L23 33 36 43M19 45L31 32 43 45" stroke="#78533c" stroke-width="4"/><path d="M23 40Q19 31 29 25Q38 34 30 42Z" fill="#eaaa58"/><path d="M10 18H50Q48 38 30 38Q12 38 10 18Z" fill="#455861"/><ellipse cx="30" cy="18" rx="20" ry="6" fill="#789b74"/><path d="M23 13Q18 8 25 3M34 12Q39 7 34 1" stroke="#d6e9dc" fill="none" opacity=".9"/>',
	"enchanters_workshop":'<path d="M5 22H48V47H5Z" fill="#687981"/><path d="M3 22L25 7 53 22Z" fill="#c7dce3"/><path d="M14 47V27H38V47" fill="#303e48"/><path d="M18 33H35L31 37H28V42H23V37Z" fill="#a8c1cc"/><path d="M40 10V2H48V16" fill="#546670"/><path d="M39 3H49" stroke="#e2e9e9"/><path d="M45 38L50 32 55 38 50 44Z" fill="#93dbeb"/>',
	"crystal_ball":'<path d="M12 44H48L42 37H18Z" fill="#6e7480"/><path d="M23 38L20 25H40L37 38" fill="#73624b"/><circle cx="30" cy="18" r="13" fill="#7290b7"/><path d="M22 17Q23 8 33 9" stroke="#e0f3ff" stroke-width="3" fill="none"/><path d="M30 11L35 19 26 24 30 11" fill="#b7def1" opacity=".7"/>',
	"scriptorium":'<path d="M3 22L29 5 56 22V45H3Z" fill="#6d777e"/><path d="M1 22L29 3 58 22 48 22 29 10 9 22Z" fill="#dae5e6"/><rect x="10" y="27" width="40" height="14" fill="#a2774b"/><path d="M15 30L28 33V39L15 36ZM28 33L43 30V36L28 39Z" fill="#f2d7a1"/><path d="M38 13L45 7 42 19" stroke="#c5d9e5" fill="none"/>',
	"celestial_telescope":'<path d="M15 47L30 25 45 47M30 25V47" stroke="#615c56" stroke-width="4" fill="none"/><path d="M10 24L41 5 47 15 17 34Z" fill="#c39a55"/><path d="M36 8L41 4 48 15 43 18ZM9 24L14 21 21 32 16 35Z" fill="#527281"/><circle cx="47" cy="9" r="4" fill="#a7e1f0"/>',
	"summoning_circle":'<ellipse cx="30" cy="35" rx="27" ry="13" fill="#5c6879"/><ellipse cx="30" cy="35" rx="22" ry="9" fill="none" stroke="#c69fea" stroke-width="2"/><path d="M30 24L47 40 12 30 48 30 16 40Z" fill="none" stroke="#e0c3fa" stroke-width="1.5"/><path d="M5 29V18M55 29V18M30 24V13" stroke="#73707b" stroke-width="4"/><circle cx="5" cy="17" r="3" fill="#dca6fa"/><circle cx="55" cy="17" r="3" fill="#dca6fa"/>',
	"carrier_pigeons":'<path d="M20 48L24 20H36L40 48Z" fill="#766553"/><path d="M12 14L30 3 48 14V28H12Z" fill="#8c8270"/><path d="M10 14L30 2 50 14Z" fill="#c6dce2"/><circle cx="21" cy="19" r="3" fill="#263640"/><circle cx="39" cy="19" r="3" fill="#263640"/><path d="M47 7Q51 2 54 6Q57 2 59 4L54 10Z" fill="#e5edef"/>',
	"arcane_candle":'<path d="M13 45H47L42 37H18Z" fill="#5c707b"/><path d="M21 37V17H28V37M33 37V12H40V37" fill="#6a92aa"/><path d="M21 15Q17 8 25 4Q32 12 25 17ZM33 10Q30 4 37 0Q44 7 37 12Z" fill="#a4e8ff"/><circle cx="30" cy="23" r="20" fill="#7ed7e9" opacity=".12"/>',
	"summoning_candle":'<path d="M10 45H50L43 38H17Z" fill="#6e5962"/><path d="M18 38V23H25V38M28 38V13H36V38M39 38V22H46V38" fill="#996267"/><path d="M19 21Q15 13 22 10Q29 17 22 23ZM29 11Q25 4 32 0Q40 8 32 13ZM40 20Q36 12 43 9Q50 16 43 22Z" fill="#f5ac70"/><circle cx="31" cy="23" r="22" fill="#f99a70" opacity=".12"/>',
	"sarcophagus_of_healing":'<path d="M8 29L23 12 53 20 38 46Z" fill="#6e8289"/><path d="M8 29L38 46 38 51 8 35ZM38 46L53 20V26L38 51Z" fill="#465d68"/><path d="M15 28L25 16 46 22 35 40Z" fill="#a9c4bc"/><path d="M31 23L28 34M24 27L36 31" stroke="#d9f4d4" stroke-width="3"/><path d="M24 12Q32 7 39 13" stroke="#c8f5dd" fill="none"/>'
}


static func installed(data: Dictionary) -> Array[String]:
	var out: Array[String]=[]
	if str(data.get("base","")).is_empty():
		return out
	for id: String in SLOTS:
		if data.get("resources",[]).has(id):
			out.append(id)
	return out


static func stage(data: Dictionary) -> String:
	if str(data.get("base","")).is_empty():
		return "Expedition camp"
	var count:=installed(data).size()
	if count>=8:
		return "Established stronghold"
	if count>=4:
		return "Growing headquarters"
	if count>0:
		return "Occupied hideout"
	return "Newly claimed base"


static func losses(data: Dictionary) -> int:
	var count:=0
	for unit: Dictionary in data.get("units",[]):
		if unit.get("dead",false):
			count+=1
	return count


static func signature(data: Dictionary) -> String:
	return str([data.get("base",""),installed(data),mini(4,maxi(0,floori(float(data.get("gold",0))/100.0))),mini(5,losses(data)),RedKingCampaign.economy_locked(data)])


static func summary(data: Dictionary) -> String:
	var text:="%s · %d installed facilities · %d expeditions"%[stage(data),installed(data).size(),int(data.get("games",0))]
	if losses(data)>0:
		text+=" · %d recorded roster losses"%losses(data)
	if RedKingCampaign.economy_locked(data):
		text+=" · inaccessible"
	return text


static func svg(data: Dictionary) -> String:
	var parts:=PackedStringArray()
	parts.append('<svg xmlns="http://www.w3.org/2000/svg" width="480" height="160" viewBox="0 0 480 160"><rect width="480" height="160" fill="#cddde2"/><path d="M0 28Q120 11 240 30T480 24V160H0Z" fill="#b9ced6"/><path d="M0 75Q120 66 240 75T480 75V91Q360 97 240 89T0 93Z" fill="#9eb2bc"/><path d="M218 0L260 0 252 160 217 160Z" fill="#9eb2bc" opacity=".5"/><path d="M0 150Q100 135 240 151T480 147V160H0Z" fill="#dde8ea"/>')
	var owned:=installed(data)
	for i in SLOTS.size():
		var id: String=SLOTS[i]
		if not owned.has(id):
			continue
		var x:=10+(i%6)*80
		var y:=6+floori(float(i)/6.0)*82
		parts.append('<g transform="translate(%d %d)" stroke="#354650" stroke-width="1.25" stroke-linejoin="round"><ellipse cx="30" cy="48" rx="30" ry="7" fill="#8097a4" opacity=".65" stroke="none"/>%s</g>'%[x,y,MOTIFS[id]])
	# A campfire and modest supply crates stay independent of facility purchases.
	parts.append('<g transform="translate(448 98)"><ellipse cx="11" cy="39" rx="17" ry="6" fill="#9baeb6"/><path d="M0 38L20 31M2 31L22 38" stroke="#745743" stroke-width="3"/><path d="M10 35Q2 22 13 12Q23 23 15 35Z" fill="#df995a"/><path d="M12 34Q8 27 14 22Q18 30 12 34Z" fill="#f4dc8b"/></g>')
	var crates:=mini(4,maxi(0,floori(float(data.get("gold",0))/100.0)))
	for i in crates:
		var x:=8+i*13
		parts.append('<g transform="translate(%d 145)"><path d="M0 0L8 -4 16 0 16 10 0 10Z" fill="#8c7458" stroke="#514a43"/><path d="M0 0H16M8 0V10" stroke="#d4b98b"/></g>'%x)
	for i in mini(5,losses(data)):
		parts.append('<g transform="translate(%d 143)"><path d="M0 9V0Q4 -7 8 0V9Z" fill="#728592" stroke="#4f626d"/><path d="M2 3H6M4 1V6" stroke="#c9d7dd"/></g>'%[380+i*12])
	if RedKingCampaign.economy_locked(data):
		parts.append('<rect width="480" height="160" fill="#26313e" opacity=".48"/>')
	parts.append('</svg>')
	return "".join(parts)
