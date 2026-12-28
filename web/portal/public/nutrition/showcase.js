const $=s=>document.querySelector(s)
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
const fold=s=>s.toLowerCase().normalize('NFD').replace(/\p{M}/gu,'').replaceAll('đ','d').trim()
const features=[
 ['meal_lunch.jpg','Smart Meal Planner','Gợi ý thực đơn theo sở thích, nguyên liệu và ngân sách.'],
 ['food_mon_nuoc.jpg','Thư viện món Việt','Tra cứu món ăn, thành phần và thông tin dinh dưỡng.'],
 ['calorie_bg.jpg','Nhật ký dinh dưỡng','Theo dõi bữa ăn, năng lượng và dưỡng chất trên ứng dụng.'],
 ['meal_snack.jpg','AI nhận diện món','Chụp ảnh để nhận gợi ý tên món Việt và xác nhận kết quả.'],
 ['meal_breakfast.jpg','Danh sách đi chợ','Tổng hợp nguyên liệu, dự trù chi phí và chia sẻ danh sách.'],
 ['meal_dinner.jpg','Thống kê & nước uống','Xem xu hướng theo ngày, tuần và theo dõi lượng nước.']
]
$('#features-grid').innerHTML=features.map(([img,title,desc])=>'<article><img loading="lazy" src="assets/'+img+'" alt=""><div><h3>'+title+'</h3><p>'+desc+'</p></div></article>').join('')
const images={'Món nước':'mon_nuoc','Món cơm/xôi':'com_xoi','Món kho/xào':'kho_xao','Món chiên/nướng':'chien_nuong','Món bánh':'mon_banh','Món luộc':'luoc','Món gỏi/nộm':'goi_nom','Món canh/lẩu':'canh_lau','Món tráng miệng/chè':'trang_mieng'}
const img=f=>'assets/food_'+(images[f.group]||(f.drink?'drink':'default'))+'.jpg'
let foods=[],limit=24,visible=[]
function render(){
 const q=fold($('#search').value),group=$('#group').value,veg=$('#veg').checked
 visible=foods.filter(f=>(!q||fold(f.name).includes(q))&&(!group||f.group===group)&&(!veg||f.vegetarian))
 $('#count').textContent=visible.length+' món · Đang xem '+Math.min(limit,visible.length)+' · Ảnh minh họa theo nhóm'
 $('#cards').innerHTML=visible.slice(0,limit).map((f,i)=>'<button class="food" data-index="'+i+'"><img loading="lazy" src="'+img(f)+'" alt=""><span><b>'+esc(f.name)+'</b><small>'+esc(f.group)+' · '+esc(f.calories)+' kcal</small></span></button>').join('')
 $('#more').hidden=limit>=visible.length
}
for(const id of ['search','group','veg'])$('#'+id).addEventListener(id==='search'?'input':'change',()=>{limit=24;render()})
$('#more').onclick=()=>{limit+=48;render()}
$('#cards').onclick=e=>{
 const b=e.target.closest('[data-index]');if(!b)return
 const f=visible[Number(b.dataset.index)]
 $('#detail-body').innerHTML='<img src="'+img(f)+'" alt="Ảnh minh họa"><h2>'+esc(f.name)+'</h2><p>'+esc(f.group)+' · '+esc(f.servingGrams)+' g / phần</p><div class="metrics">'+[['Năng lượng',f.calories,'kcal'],['Đạm',f.protein,'g'],['Tinh bột',f.carbs,'g'],['Chất béo',f.fat,'g'],['Chất xơ',f.fiber,'g']].filter(x=>x[1]!=null).map(([k,v,u])=>'<div><small>'+k+'</small><b>'+esc(v)+' '+u+'</b></div>').join('')+'</div><h3>Thành phần</h3><ul>'+((f.ingredients||[]).map(x=>'<li>'+esc(x)+'</li>').join(''))+'</ul><small>Giá trị tham khảo từ thư viện ứng dụng.</small>'
 $('#detail').showModal()
}
$('#close').onclick=()=>$('#detail').close()
$('#detail').addEventListener('click',e=>{if(e.target===$('#detail'))$('#detail').close()})
fetch('./assets/vn_foods.json').then(r=>{if(!r.ok)throw Error();return r.json()}).then(data=>{
 foods=data
 for(const g of [...new Set(foods.map(f=>f.group))])$('#group').add(new Option(g,g))
 render()
}).catch(()=>{$('#count').textContent='Chưa tải được thư viện. Vui lòng tải lại trang.'})
