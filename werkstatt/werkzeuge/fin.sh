E=$1; F=/home/user/shorts/$2.mp4
ffmpeg -nostdin -v error -y -framerate 30 -i $E/f/%05d.jpg -i $E/mix.wav -vf "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p" -colorspace bt709 -color_primaries bt709 -color_trc bt709 -c:v libx264 -preset fast -crf 19 -c:a aac -b:a 192k -ar 48000 -shortest -movflags +faststart $F
ffprobe -v error -show_entries format=duration,size:stream=codec_name,width,height -of compact $F; ffmpeg -nostdin -hide_banner -i $F -af ebur128=peak=true -f null - 2>&1 | tail -14 | grep -E 'I:|Peak:'
ffmpeg -nostdin -v error -y -i $F -vf "fps=1/2,scale=200:-1,tile=12x3" -frames:v 1 $E/fin.jpg
