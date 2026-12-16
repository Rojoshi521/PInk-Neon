shader_type canvas_item;
render_mode unshaded;
// Source coordinates stay fixed as the joints move.
uniform int id;
uniform vec2 art_size;
uniform float clock;
uniform float walk;
uniform float beat;
uniform float hide_body;
uniform float flash;
uniform vec4 joints;
uniform vec4 accent : source_color;
varying vec4 modulation;
vec2 hinge(vec2 p, vec2 pivot, float angle){
	float c=cos(angle),s=sin(angle);
	return pivot+mat2(vec2(c,s),vec2(-s,c))*(p-pivot)-p;
}
float region(vec2 p,vec2 center,vec2 radius){
	return 1.0-smoothstep(.55,1.0,length((p-center)/radius));
}
void vertex(){
	modulation=COLOR;
	vec2 p=UV*art_size;
	vec2 d=vec2(0.0);
	float s=sin(clock*3.2);
	float stride=sin(clock*11.);
	if(id==0){
		// The elbow bellows take the recoil. Feet stay planted under the cabinet.
		float l=1.-smoothstep(193.,310.,p.x);
		float r=smoothstep(657.,762.,p.x);
		float arm=1.-smoothstep(645.,790.,p.y);
		d+=arm*l*hinge(p,vec2(305.,563.),-.028*s-joints.x*.31);
		d+=arm*r*hinge(p,vec2(670.,610.),.034*s+joints.y*.38);
		d.y+=arm*195.*(joints.x*l+joints.y*r);
		d.y-=walk*smoothstep(927.,1080.,p.y)*max(0.,stride*sign(p.x-490.))*61.;
		d.y+=joints.z*28.*region(p,vec2(480.,952.),vec2(159.,57.));
		d.y+=s*6.*(1.-smoothstep(930.,1040.,p.y));
	}else if(id==1){
		float tails=1.-smoothstep(143.,344.,p.y);
		float fan=clamp((p.x-620.)/310.,-1.,1.);
		d+=tails*hinge(p,vec2(610.,353.),.073*sin(clock*3.+p.x*.007)+fan*joints.x);
		d+=hinge(p,vec2(555.,369.),joints.y-.036*s)*(1.-smoothstep(312.,528.,p.x))*smoothstep(313.,445.,p.y);
		d+=hinge(p,vec2(807.,417.),joints.z+.11*s)*smoothstep(824.,903.,p.x)*smoothstep(280.,344.,p.y)*(1.-smoothstep(459.,506.,p.y));
		d.y+=(6.*s+joints.w*23.)*(1.-smoothstep(420.,535.,p.y));
		d.x+=13.*sin(clock*10.)*walk*smoothstep(523.,653.,p.y);
	}else if(id==2){
		// Free-floating gloves, baton, hinged piano lid and wheels.
		float left=(1.-smoothstep(271.,329.,p.x-0.60*max(0.,220.-p.y)))*(1.-smoothstep(391.,485.,p.y));
		float right=smoothstep(935.,987.,p.x)*smoothstep(225.,282.,p.y)*(1.-smoothstep(407.,480.,p.y));
		d+=left*(hinge(p,vec2(230.,357.),joints.x+.095*s)+vec2(0.,joints.x*75.+12.*s));
		d+=right*(hinge(p,vec2(1009.,389.),joints.y-.10*s)+vec2(0.,-joints.y*84.-11.*s));
		d+=hinge(p,vec2(365.,323.),joints.z+.017*s)*(1.-smoothstep(112.,342.,p.y))*(1.-left-right)*(1.-smoothstep(892.,932.,p.x));
		d.y+=(7.*s+beat*13.)*(1.-smoothstep(469.,631.,p.y));
		d.y-=max(0.,stride*sign(p.x-572.))*20.*walk*smoothstep(511.,658.,p.y);
	}else{
		float tail=(1.-smoothstep(121.,257.,p.y))*(1.-smoothstep(542.,710.,p.x));
		d+=hinge(p,vec2(224.,282.),joints.x+.055*s)*tail;
		float gills=(1.-smoothstep(270.,479.,p.y))*smoothstep(365.,499.,p.x)*smoothstep(174.,259.,p.y);
		d+=hinge(p,vec2(795.,517.),(2.*smoothstep(707.,920.,p.x)-1.)*(joints.y+.037*sin(clock*5.)))*gills;
		d.y+=region(p,vec2(776.,615.),vec2(182.,59.))*joints.z*32.;
		d.y+=region(p,vec2(779.,395.),vec2(270.,196.))*s*10.;
		d.x+=walk*stride*27.*smoothstep(494.,631.,p.y)*sign(p.x-388.);
		d.y-=walk*max(0.,stride*sign(p.x-388.))*29.*smoothstep(552.,639.,p.y);
	}
	VERTEX=p-art_size*.5+d;
}
float ink_line(vec2 p,vec2 a,vec2 b,float width){
	vec2 d=b-a;
	return 1.-smoothstep(width-1.,width,length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.)));
}
void fragment(){
	vec2 p=UV*art_size;
	vec3 c=texture(TEXTURE,UV).rgb;
	// Key only the night-blue backing. Keep black inks and interior shadows.
	vec3 v=c*255.;
	float mask=0.;
	if(id==0){
		if(p.y>1134. || (p.y<60. && p.x<260.)) discard;
		mask=ink_line(p,vec2(501.,164.),vec2(427.,810.),148.);
		mask=max(mask,ink_line(p,vec2(356.,880.),vec2(595.,901.),74.));
		c+=accent.rgb*joints.z*region(p,vec2(483.,903.),vec2(130.,50.))*.72;
	}else if(id==1){
		if(p.y>740. || (p.y<62. && (p.x<230. || p.x>990.))) discard;
		mask=ink_line(p,vec2(547.,581.),vec2(716.,606.),107.);
		mask=max(mask,ink_line(p,vec2(472.,637.),vec2(748.,665.),52.));
		mask=max(mask,ink_line(p,vec2(632.,299.),vec2(750.,354.),97.));
		mask=max(mask,ink_line(p,vec2(451.,362.),vec2(683.,384.),63.));
		mask=max(mask,ink_line(p,vec2(816.,315.),vec2(837.,292.),47.));
		mask=max(mask,ink_line(p,vec2(769.,611.),vec2(743.,664.),45.));
		if(hide_body>.0){
			float edge=743.-hide_body*(453.+111.*(1.-smoothstep(31.,209.,abs(p.x-681.))));
			if(p.y>edge) discard;
			mask*=smoothstep(0.,36.,edge-p.y);
		}
		c+=vec3(.4,.65,.02)*beat*region(p,vec2(241.,492.),vec2(204.,189.));
	}else if(id==2){
		if(p.y>713. || (p.y<60. && (p.x<232. || p.x>990.))) discard;
		mask=ink_line(p,vec2(425.,401.),vec2(845.,411.),78.);
		mask=max(mask,ink_line(p,vec2(350.,451.),vec2(889.,447.),45.));
		mask=max(mask,ink_line(p,vec2(523.,477.),vec2(760.,480.),57.));
		mask=max(mask,ink_line(p,vec2(401.,524.),vec2(330.,560.),33.));
		mask=max(mask,ink_line(p,vec2(347.,550.),vec2(310.,622.),23.));
		mask=max(mask,ink_line(p,vec2(620.,576.),vec2(570.,635.),20.));
		mask=max(mask,ink_line(p,vec2(870.,534.),vec2(890.,609.),22.));
		if(p.y>374. && p.y<510. && p.x>450. && p.x<912. && c.g>.47)
			c=mix(c,c*accent.rgb,beat*.83);
	}else{
		if(p.y>712. || (p.y<60. && (p.x<236. || p.x>990.))) discard;
		mask=ink_line(p,vec2(717.,519.),vec2(899.,522.),85.);
		mask=max(mask,ink_line(p,vec2(355.,362.),vec2(682.,369.),98.));
		if(c.g>c.b*1.45 && c.g>.5) c+=vec3(.1,.45,.15)*beat;
	}
	// Retain the thin keyline around the bright shapes, including detached props.
	if(mask<1.){
		float light=max(max(v.r,v.g),v.b*.72);
		if(id==1 && p.y<667. && v.r>29.) light=max(light,(v.r-v.g)*4.+v.g*.85);
		if(id==2 && p.y<629. && p.x>303. && p.x<935. && p.y>449.-p.x*.57 && p.y>80.-(p.x-703.)*.46){
			light=max(light,(v.r-v.g)*4.+v.b*.57);
			light=max(light,(v.b-v.g)*2.1-8.);
		}
		if(id==1 && p.y>673. && v.r<43. && v.b<59.) light=0.;
		if(light<53.){
			vec3 near=vec3(0.);
			for(int i=0;i<8;i++){
				float angle=float(i)*.785398;
				near=max(near,texture(TEXTURE,UV+vec2(cos(angle),sin(angle))*5.6/art_size).rgb);
			}
			light=max(light,max(near.r,near.g)*221.);
		}
		mask=max(mask,smoothstep(35.,52.,light));
	}
	if(id==1 && hide_body>.0) mask*=smoothstep(0.,38.,743.-hide_body*(453.+111.*(1.-smoothstep(31.,209.,abs(p.x-681.))))-p.y);
	COLOR=vec4(mix(c,vec3(1.,.08,.15),flash),mask)*modulation;
}
