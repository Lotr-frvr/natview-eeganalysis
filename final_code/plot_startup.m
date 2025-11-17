% usage: pass the EEG struct for each step, e.g. plot_startup(EEG0,'raw');
function plot_startup(EEG, name)
	tmax = 60; % seconds
	samps = 1:round(min(tmax, EEG.xmax)*EEG.srate);
	figure('Name', ['Start plot: ' name]);
	plot((samps-1)/EEG.srate, EEG.data(1:min(8,size(EEG.data,1)),samps)'); 
	legend({EEG.chanlocs(1:min(8,end)).labels}, 'Location','eastoutside');
	xlabel('Time (s)'); ylabel('uV'); title(['First ' num2str(tmax) ' s - ' name]);
end

