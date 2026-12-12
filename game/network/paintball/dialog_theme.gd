extends RefCounted


static func create() -> Theme:
	var theme_ := Theme.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("174743")
	paper.set_corner_radius_all(18)
	theme_.set_stylebox("panel","PanelContainer",paper)
	for kind in ["Button","OptionButton"]:
		for state in ["normal","hover","pressed","disabled","focus"]:
			var face := StyleBoxFlat.new()
			face.set_corner_radius_all(10)
			face.set_content_margin_all(7)
			face.bg_color = {"normal":Color("29635a"),"hover":Color("387d6c"),"pressed":Color("337362"),"disabled":Color("37524f"),"focus":Color.TRANSPARENT}[state]
			if state == "focus":
				face.set_border_width_all(2)
				face.border_color = Color("ffcc6b")
			theme_.set_stylebox(state,kind,face)
	return theme_
