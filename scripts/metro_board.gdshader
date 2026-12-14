shader_type canvas_item;
uniform bool locked = true;
uniform int selected = 0;
const vec2 size = vec2(1672.,941.);

void fragment(){
	vec2 p = UV * size;
	if(p.x >= 1286. && p.x < 1637. && p.y >= 338. && p.y < 594.){
		int row = int((p.y-338.)/64.);
		float y = p.y - 366. - 64.*float(row);
		if(abs(y)<28.){
			// Recover glyph coverage from the sign, including its inverse first row.
			float ink = row==0 ? 1.-smoothstep(.13,.76,COLOR.r) : smoothstep(.32,.85,COLOR.g);
			if(p.x<1329. || p.x>1619. || abs(y)>19.) ink=0.;
			float grid = .96+.04*cos(p.y*3.14)*cos(p.x*3.14);
			vec3 dark = vec3(.078,.036,.105);
			vec3 light = vec3(1.,.91,.98);
			vec3 pink = vec3(1.,.19+.055*sin(TIME*4.),.58);
			if(row==0 && locked){
				COLOR.rgb = mix(dark,vec3(.55,.45,.56),ink)*grid;
			}else if(row==selected){
				if(p.x>1303. && p.x<1325.-1.2*abs(y)) ink=1.;
				COLOR.rgb = mix(pink,dark,ink)*grid;
			}else{
				COLOR.rgb = mix(dark,light,ink)*grid;
			}
		}
	}
}
